import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:media_kit/media_kit.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:flutter_windowmanager_plus/flutter_windowmanager_plus.dart';
import 'package:get/get.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shobaki_academy/controller/auth_controller.dart';
import 'package:shobaki_academy/controller/network_controller.dart';
import 'package:shobaki_academy/controller/security_controller.dart';
import 'package:shobaki_academy/controller/version_controller.dart';
import 'package:shobaki_academy/controller/watermark_controller.dart';
import 'package:shobaki_academy/controller/windows_player_options.dart';
import 'package:shobaki_academy/services/device_guard.dart';
import 'package:shobaki_academy/services/diagnostic_log.dart';
import 'package:shobaki_academy/services/diagnostics_console.dart';
import 'package:shobaki_academy/services/locale_db.dart';
import 'package:shobaki_academy/services/router.dart';
import 'package:shobaki_academy/theme.dart';
import 'package:shobaki_academy/view/sub/protection_overlay.dart';
import 'package:shobaki_academy/view/sub/watermark.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:window_manager/window_manager.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set global HttpOverrides to allow self-signed / MITM-inspected
  // certificates (enterprise proxies, antivirus). Must be set before any
  // HttpClient is created (Supabase, Image.network, SfPdfViewer, ...).
  // DANGER!! Disables certificate validation app-wide.
  HttpOverrides.global = MyHttpOverrides();

  if (Platform.isAndroid || Platform.isIOS || Platform.isLinux) {
    try {
      MediaKit.ensureInitialized();
    } catch (e, s) {
      debugPrint('MediaKit.ensureInitialized failed: $e\n$s');
    }
  }
  if (Platform.isWindows) {
    // FVP is the video_player backend on Windows (libmdk/FFmpeg). Register
    // explicitly so the MDK read-ahead and network-reconnect options below are
    // applied; it is already auto-registered via dartPluginClass, so this call
    // is also safe on other platforms.
    fvp.registerWith(options: buildWindowsFvpOptions());
  }

  await dotenv.load(fileName: '.env');
  // Single diagnostics switch: must be decided before anything can touch
  // projectLogger, whose filter (and the whole console/banner surface)
  // reads this flag at first use.
  diagnosticsEnabled = parseDiagEditionEnv(dotenv.env['DIAG_EDITION']);

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON']!,
  );

  await Get.putAsync(() async => await LocalDB().init(), permanent: true);

  if (Platform.isWindows || Platform.isMacOS) {
    // Initialize window manager BEFORE runApp
    await windowManager.ensureInitialized();
  }

  // Android secure flag
  if (Platform.isAndroid) {
    try {
      await FlutterWindowManagerPlus.addFlags(
        FlutterWindowManagerPlus.FLAG_SECURE,
      );
    } catch (e, s) {
      debugPrint('FlutterWindowManagerPlus.addFlags failed: $e\n$s');
    }
  }

  final noScreenshot = NoScreenshot.instance;

  // Enable screenshot prevention
  try {
    await noScreenshot.screenshotOff();
  } catch (e, s) {
    debugPrint('NoScreenshot.screenshotOff failed: $e\n$s');
  }

  // await SentryFlutter.init((options) {
  //   options.dsn =
  //       'https://9c4e18f37e4082692ea17e1e94d4937a@o4509969754685440.ingest.de.sentry.io/4511492327866448';
  //   // Adds request headers and IP for users,
  //   // visit: https://docs.sentry.io/platforms/dart/data-management/data-collected/ for more info
  //   options.sendDefaultPii = true;
  //   options.environment = kReleaseMode ? 'production' : 'debug';
  // }, appRunner: () => runApp(SentryWidget(child: MyApp())));
  runApp(const MyApp());
}

class GlobalBindings extends Bindings {
  @override
  void dependencies() {
    Get.put(WatermarkController(), permanent: true);
    Get.put(NetworkController(), permanent: true);
    Get.put(DeviceGuardController(), permanent: true);
    Get.put(AuthController(), permanent: true);
    Get.put(VersionController(), permanent: true);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final securityController = Get.put(SecurityController(), permanent: true);

    return GetMaterialApp(
      initialBinding: GlobalBindings(),
      debugShowCheckedModeBanner: false,
      getPages: AppRouter.routes,
      theme: AppTheme.mainTheme,
      title: 'Al Shobaki Academy',

      builder: (context, child) {
        return Column(
          children: [
            // Diagnostics edition only: a fixed top strip marking this build
            // and opening the log console. Collapses to nothing in regular
            // builds, so the layout below is untouched in production.
            const DiagnosticsConsoleBanner(),
            Expanded(
              child: Stack(
                children: [
                  // Main app
                  child!,

                  // Your watermark
                  const PermanentWatermark(),

                  // Security overlay
                  Obx(() {
                    if (securityController.isScreenshotDetected.value) {
                      return const ScreenshotAlertBanner();
                    }
                    if (!securityController.isRecordingDetected.value) {
                      return const SizedBox.shrink();
                    }
                    return RecordingDetectedOverlay(
                      controller: securityController,
                    );
                  }),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
