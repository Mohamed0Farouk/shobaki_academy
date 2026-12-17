import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shobaki_academy/controller/video_playback_controller.dart';
import 'package:shobaki_academy/controller/bunny_player_tuning.dart';
import 'package:shobaki_academy/controller/bunny_webview_player_adapter.dart';
import 'package:shobaki_academy/controller/media_kit_player_adapter.dart';
import 'package:shobaki_academy/controller/network_controller.dart';
import 'package:shobaki_academy/controller/video_player_adapter.dart';
import 'package:shobaki_academy/services/diagnostics_console.dart';
import 'package:shobaki_academy/services/player_messages.dart';
import 'package:shobaki_academy/view/sub/bunny_webview_player.dart';
import 'package:shobaki_academy/view/sub/video_player_controls.dart';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:shobaki_academy/controller/watermark_controller.dart';
import 'package:window_manager/window_manager.dart';

class VideoPlayerView extends StatefulWidget {
  final String videoUrl;
  final String? lectureTitle;
  final String? lectureId;
  final int maxSessionDurationSeconds;

  /// Raw `topics.library_id` of the owning topic; only the Windows embed
  /// player needs it.
  final Object? bunnyLibraryId;

  const VideoPlayerView({
    super.key,
    required this.videoUrl,
    this.lectureTitle,
    this.lectureId,
    this.bunnyLibraryId,
    this.maxSessionDurationSeconds = VideoPlaybackController.defaultMaxSessionSeconds,
  });

  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _FullscreenWindowListener with WindowListener {
  _FullscreenWindowListener(this.onChanged);

  final void Function(bool) onChanged;

  @override
  void onWindowEnterFullScreen() => onChanged(true);

  @override
  void onWindowLeaveFullScreen() => onChanged(false);
}

class _VideoPlayerViewState extends State<VideoPlayerView> {
  /// Kill switch for the hidden player-backend toggle (long-press on the page
  /// title). False blocks the entry point without deleting the feature: the
  /// confirmation dialog, `switchPlayerBackend()` and the persisted
  /// `player_backend` preference all stay, and flipping this to true brings
  /// the long-press back.
  static const bool _kAllowPlayerBackendSwitch = false;

  final WatermarkController watermarkController =
      Get.find<WatermarkController>();
  late final VideoPlaybackController ctrl;

  final Rx<ChewieController?> _chewieController = Rx<ChewieController?>(null);
  StreamSubscription<bool>? _loadingSub;
  late Worker _qualityWorker;

  /// Every platform now boots the player surface right away, so the loading
  /// hint is exactly that: a small, tap-through spinner that starts with the
  /// page and retires for good on the earlier of "media loaded" or
  /// [_loadingHintGrace]. Nothing in the app shows a blocking loading state
  /// for the stream itself.
  static const Duration _loadingHintGrace = Duration(seconds: 10);
  bool _loadingHintExpired = false;
  Timer? _loadingHintTimer;

  VideoController? _videoController;
  _FullscreenWindowListener? _fsListener;

  /// Diagnostics edition only: everything the console needs from this page,
  /// filled while it is open and re-filled by the next page instance.
  String? _appVersionText;
  bool _consoleCollectorsWired = false;
  Worker? _playerReadyWorker;

  /// App-side row for the console status bar. Player numbers come from
  /// [VideoPlaybackController.diagnosticsStatus]; this one describes the app.
  Map<String, dynamic> _collectAppStatus() {
    final network = Get.isRegistered<NetworkController>()
        ? Get.find<NetworkController>().connectedToInternet.value
        : null;
    return {
      'platform':
          '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'build': kReleaseMode ? 'release' : 'debug',
      if (_appVersionText != null) 'app': _appVersionText!,
      'network': network ?? 'unknown',
    };
  }

  // On Android, attaching the surface immediately (instead of waiting for the
  // video parameters) avoids the known "audio plays but video stays black"
  // issue with HLS streams. The flag is Android-only and ignored elsewhere.
  // When the controller is reset on retry, a brand-new Player is used, so the
  // VideoController must be rebuilt against it instead of reusing the stale one.
  VideoController get _mediaKitVideoController {
    final nativePlayer = (ctrl.player as MediaKitPlayerAdapter).nativePlayer;
    if (_videoController == null ||
        !identical(_videoController!.player, nativePlayer)) {
      _videoController = VideoController(
        nativePlayer,
        configuration: Platform.isAndroid
            ? const VideoControllerConfiguration(
                androidAttachSurfaceAfterVideoParameters: false,
              )
            : const VideoControllerConfiguration(),
      );
    }
    return _videoController!;
  }

  /// The native controller Chewie wraps, or null when the active backend has
  /// no [VideoPlayerController] behind it - the Bunny webview on Windows.
  /// Every Chewie setup path treats null as "nothing to build yet", which is
  /// exactly right for a player that draws its own controls.
  VideoPlayerController? get _nativeCtrl {
    if (!ctrl.playerReady.value) return null;
    final player = ctrl.player;
    if (player is VideoPlayerAdapter) return player.nativeController;
    return null;
  }

  void _initChewie({bool autoPlay = true}) {
    final videoCtrl = _nativeCtrl;
    if (videoCtrl == null) return;
    if (_chewieController.value?.videoPlayerController == videoCtrl) return;
    _chewieController.value?.dispose();
    _chewieController.value = ChewieController(
      videoPlayerController: videoCtrl,
      autoPlay: autoPlay,
      allowFullScreen: true,
      showControls: true,
      customControls: VideoControls(
        controller: ctrl,
        onFullscreenToggle: _toggleFullScreen,
      ),
      errorBuilder: (ctx, msg) => Center(
        child: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    ctrl = Get.put(VideoPlaybackController(
      widget.videoUrl,
      maxSessionDurationSeconds: widget.maxSessionDurationSeconds,
      bunnyLibraryId: widget.bunnyLibraryId,
      lectureTitle: widget.lectureTitle,
      lectureId: widget.lectureId,
    ));

    _qualityWorker = ever(ctrl.currentQualityIndex, (_) {
      if (Platform.isMacOS || Platform.isWindows || Platform.isIOS) {
        _initChewie(autoPlay: ctrl.lastPlayIntent.value);
      }
    });

    if (Platform.isWindows || Platform.isMacOS) {
      _fsListener = _FullscreenWindowListener((fullscreen) {
        if (ctrl.isFullScreen.value != fullscreen) {
          ctrl.isFullScreen.value = fullscreen;
        }
      });
      windowManager.addListener(_fsListener!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      watermarkController.updateWaterMarkState(true);
    });

    _loadingSub = ctrl.isLoading.listen((loading) {
      // _initChewie is identity-guarded (only rebuilds when the underlying
      // VideoPlayerController changed) and a no-op on media_kit platforms.
      // Calling it on every load completion also rebuilds Chewie after a
      // retry-reset on Windows, where a brand-new adapter is created.
      if (!loading) {
        _initChewie();
      }
    });

    _loadingHintTimer = Timer(_loadingHintGrace, () {
      if (mounted) setState(() => _loadingHintExpired = true);
    });

    if (!ctrl.isLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initChewie());
    }

    _wireDiagnosticsConsole();
  }

  /// Diagnostics edition only: points the console at this player's live
  /// snapshot; the console itself is opened from the global top strip.
  /// Regular builds compile this out via [DiagnosticsConsoleHost.supported].
  void _wireDiagnosticsConsole() {
    final host = DiagnosticsConsoleHost.instance;
    if (!host.supported) return;
    host.playerStatusCollector = () => ctrl.diagnosticsStatus();
    host.appStatusCollector = _collectAppStatus;
    _consoleCollectorsWired = true;
    _playerReadyWorker = ever(ctrl.playerReady, (_) => _attachPlayerExperiments());
    _attachPlayerExperiments();
    unawaited(PackageInfo.fromPlatform().then((info) {
      if (!mounted) return;
      setState(() {
        _appVersionText = 'v${info.version} (${info.buildNumber})';
      });
    }, onError: (_) {}));
  }

  /// macOS diagnostics only: the console's experiment row calls back into the
  /// Bunny webview. Other platforms and the native player leave the row empty.
  void _attachPlayerExperiments() {
    final host = DiagnosticsConsoleHost.instance;
    if (!host.supported || !Platform.isMacOS || !ctrl.playerReady.value) return;
    final player = ctrl.player;
    if (player is! BunnyWebviewPlayerAdapter) {
      host.experiments = const [];
      host.experimentRunner = null;
      return;
    }
    host.experiments = [
      for (final experiment in kMacosPlayerExperiments)
        DiagnosticsExperiment(experiment.id, experiment.label),
    ];
    host.experimentRunner = player.applyPlayerExperiment;
  }

  void _clearPlayerExperiments() {
    final host = DiagnosticsConsoleHost.instance;
    host.experiments = const [];
    host.experimentRunner = null;
    host.activeExperimentId = null;
  }

  @override
  void dispose() {
    if (_fsListener != null) {
      windowManager.removeListener(_fsListener!);
      _fsListener = null;
    }
    if (Platform.isWindows || Platform.isMacOS && ctrl.isFullScreen.value) {
      unawaited(_exitWindowFullScreen());
    }
    _qualityWorker.dispose();
    _loadingSub?.cancel();
    _loadingHintTimer?.cancel();
    _playerReadyWorker?.dispose();
    if (_consoleCollectorsWired) {
      final host = DiagnosticsConsoleHost.instance;
      if (host.appStatusCollector == _collectAppStatus) {
        host.appStatusCollector = null;
      }
      host.playerStatusCollector = null;
      _clearPlayerExperiments();
      _consoleCollectorsWired = false;
    }
    _chewieController.value?.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      watermarkController.updateWaterMarkState(false);
    });
    ctrl.cleanup();
    Get.delete<VideoPlaybackController>();
    super.dispose();
  }

  Future<void> _exitWindowFullScreen() async {
    try {
      await windowManager.setFullScreen(false);
    } catch (_) {
      // Non-fatal: the window stays fullscreen until the user toggles it off.
    }
  }

  void _handleLeave() {
    ctrl.stopTracking();
  }

  void _toggleFullScreen() {
    final target = !ctrl.isFullScreen.value;
    ctrl.isFullScreen.value = target;
    // Drive the real OS window on desktop. window_manager is only initialized
    // on Windows/macOS (see main.dart).
    if (Platform.isWindows || Platform.isMacOS) {
      try {
        windowManager.setFullScreen(target);
      } catch (_) {
        // Revert the in-app state if the native call failed.
        ctrl.isFullScreen.value = !target;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final fullscreen = ctrl.isFullScreen.value;

      return PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) return;
          ctrl.stopTracking();
        },
        child: Scaffold(
          floatingActionButton: fullscreen
              ? null
              : FloatingActionButton(
                  onPressed: () {
                    _handleLeave();
                    Get.offAllNamed("/home");
                  },
                  child: Icon(
                    Icons.home,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,

          appBar: fullscreen
              ? null
              : AppBar(
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () {
                      _handleLeave();
                      Get.back();
                    },
                  ),
                  title: GestureDetector(
                    // Windows escape hatch: long-press swaps the in-app Bunny
                    // webview for the classic native player, or back, without
                    // leaving the lecture. Deliberately not a visible button.
                    // Currently disabled via the kill switch; the feature
                    // (dialog, controller switch, persisted preference) is
                    // intact and comes back by flipping the flag to true.
                    onLongPress: (_kAllowPlayerBackendSwitch &&
                            Platform.isWindows)
                        ? _confirmBackendSwitch
                        : null,
                    child: Text(
                      "صفحة المشاهدة",
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(color: Colors.white),
                    ),
                  ),
                  centerTitle: true,
                ),
          body: Container(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  // Backend selection does async work (prefs, webview probe)
                  // before `player` exists; reading it now throws, so hold the
                  // loading state until the choice is made. The embed webview
                  // is checked first because it is now the default backend on
                  // every platform, not just the desktop ones.
                  child: !ctrl.playerReady.value
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        )
                      : (ctrl.player is BunnyWebviewPlayerAdapter
                            ? _buildBunnyWebviewPlayer()
                            : (ctrl.player is VideoPlayerAdapter)
                                  ? _buildChewiePlayer()
                                  : _buildMediaKitPlayer()),
                ),
                if (ctrl.qualitiesLoaded.value) _buildQualityChip(),
                if (ctrl.isStalled.value) _buildStalledOverlay(),
                // The starter hint: small, tap-through, and it retires
                // at most [_loadingHintGrace] after mount, so a load that
                // never reports success cannot pin an overlay over a
                // player that is running behind it.
                if (ctrl.isLoading.value && !_loadingHintExpired)
                  IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: const CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  ),
                if (ctrl.errorMessage.value.isNotEmpty)
                  ColoredBox(
                    color: Colors.black87,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              ctrl.errorMessage.value,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => ctrl.retry(),
                              icon: const Icon(Icons.refresh),
                              label: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildMediaKitPlayer() {
    // The missing-library path parks a placeholder VideoPlayerAdapter in
    // `ctrl.player` until its dialog pops the page; a frame can build in
    // between, and the cast inside the controls must not blow up on it.
    if (ctrl.player is! MediaKitPlayerAdapter) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    return MaterialDesktopVideoControlsTheme(
      normal: MaterialDesktopVideoControlsThemeData(
        bottomButtonBar: [
          MaterialDesktopCustomButton(
            icon: const Icon(Icons.replay_10),
            onPressed: () => ctrl.seekRelative(-10),
          ),
          const MaterialDesktopPlayOrPauseButton(),
          MaterialDesktopCustomButton(
            icon: const Icon(Icons.forward_10),
            onPressed: () => ctrl.seekRelative(10),
          ),
          MaterialDesktopCustomButton(
            icon: Obx(
              () => Text(
                '${ctrl.playbackSpeed.value}x',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            onPressed: () => ctrl.showSpeedDialog(context),
          ),
          const MaterialDesktopPositionIndicator(),
          const Spacer(),
          const MaterialDesktopVolumeButton(),
          const MaterialDesktopFullscreenButton(),
        ],
      ),
      fullscreen: MaterialDesktopVideoControlsThemeData(
        bottomButtonBar: [
          MaterialDesktopCustomButton(
            icon: const Icon(Icons.replay_10),
            onPressed: () => ctrl.seekRelative(-10),
          ),
          const MaterialDesktopPlayOrPauseButton(),
          MaterialDesktopCustomButton(
            icon: const Icon(Icons.forward_10),
            onPressed: () => ctrl.seekRelative(10),
          ),
          MaterialDesktopCustomButton(
            icon: Obx(
              () => Text(
                '${ctrl.playbackSpeed.value}x',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            onPressed: () => ctrl.showSpeedDialog(context),
          ),
          const MaterialDesktopPositionIndicator(),
          const Spacer(),
          const MaterialDesktopVolumeButton(),
          const MaterialDesktopFullscreenButton(),
        ],
      ),
      child: MaterialVideoControlsTheme(
        normal: MaterialVideoControlsThemeData(
          primaryButtonBar: [
            MaterialCustomButton(
              icon: const Icon(Icons.replay_10),
              onPressed: () => ctrl.seekRelative(-10),
            ),
            const MaterialPlayOrPauseButton(iconSize: 48.0),
            MaterialCustomButton(
              icon: const Icon(Icons.forward_10),
              onPressed: () => ctrl.seekRelative(10),
            ),
            MaterialCustomButton(
              icon: Obx(
                () => Text(
                  '${ctrl.playbackSpeed.value}x',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              onPressed: () => ctrl.showSpeedDialog(context),
            ),
          ],
          bottomButtonBar: const [
            MaterialPositionIndicator(),
            Spacer(),
            MaterialFullscreenButton(),
          ],
          seekOnDoubleTap: true,
          volumeGesture: true,
          onVolumeChanged: (v) => ctrl.player.setVolume(v * 100),
          visibleOnMount: false,
        ),
        fullscreen: MaterialVideoControlsThemeData(
          primaryButtonBar: [
            MaterialCustomButton(
              icon: const Icon(Icons.replay_10),
              onPressed: () => ctrl.seekRelative(-10),
            ),
            const MaterialPlayOrPauseButton(iconSize: 48.0),
            MaterialCustomButton(
              icon: const Icon(Icons.forward_10),
              onPressed: () => ctrl.seekRelative(10),
            ),
            MaterialCustomButton(
              icon: Obx(
                () => Text(
                  '${ctrl.playbackSpeed.value}x',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              onPressed: () => ctrl.showSpeedDialog(context),
            ),
          ],
          bottomButtonBar: const [
            MaterialPositionIndicator(),
            Spacer(),
            MaterialFullscreenButton(),
          ],
          seekOnDoubleTap: true,
          volumeGesture: true,
          onVolumeChanged: (v) => ctrl.player.setVolume(v * 100),
          visibleOnMount: false,
        ),
        child: Video(
          key: ValueKey(ctrl.playerGeneration.value),
          controller: _mediaKitVideoController,
          controls: AdaptiveVideoControls,
          onEnterFullscreen: () async {
            ctrl.isFullScreen.value = true;
          },
          onExitFullscreen: () async {
            ctrl.isFullScreen.value = false;
          },
        ),
      ),
    );
  }

  Widget _buildChewiePlayer() {
    final chewie = _chewieController.value;
    if (chewie == null) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    return Chewie(controller: chewie);
  }

  Widget _buildBunnyWebviewPlayer() {
    final player = ctrl.player;
    if (player is! BunnyWebviewPlayerAdapter) {
      return const SizedBox.shrink();
    }
    // Keyed on the generation so this Obx rebuilds after a backend switch or
    // player reset: `ctrl.player` itself is a plain field, so nothing
    // observable would otherwise change under the webview.
    return BunnyWebviewPlayer(
      key: ValueKey(ctrl.playerGeneration.value),
      adapter: player,
      ctrl: ctrl,
    );
  }

  Future<void> _confirmBackendSwitch() async {
    final usingWebview = ctrl.player is BunnyWebviewPlayerAdapter;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          usingWebview
              ? 'التبديل إلى المشغّل التقليدي؟'
              : 'التبديل إلى المشغّل المدمج؟',
        ),
        content: Text(
          usingWebview
              ? 'سيُستخدم مشغّل الفيديو المحلي بدلاً من المشغّل المدمج، وسيُحفظ هذا الاختيار.'
              : 'سيُعرض الفيديو داخل التطبيق مع طبقة الحماية، وسيُحفظ هذا الاختيار.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تبديل'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ctrl.switchPlayerBackend();
  }

  Widget _buildQualityChip() {
    return Positioned(
      top: 8,
      right: 8,
      child: Obx(() {
        final label = ctrl.qualityChipLabel;
        if (label.isEmpty) return const SizedBox.shrink();
        return Material(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(4),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () => ctrl.showQualityDialog(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.high_quality,
                    size: 14,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  /// Light-touch notice shown while the recovery ladder works on a freeze.
  ///
  /// Deliberately not a blocking overlay: the student can still see the frame
  /// they are on, which makes the eventual resume feel continuous instead of
  /// like the video restarted.
  Widget _buildStalledOverlay() {
    return ColoredBox(
      color: Colors.black26,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                PlayerMessages.stalledLabel,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
