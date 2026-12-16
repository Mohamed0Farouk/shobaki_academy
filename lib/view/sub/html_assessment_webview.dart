import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shobaki_academy/services/statics.dart';
import 'package:shobaki_academy/services/webview2_environment.dart';
import 'package:webview_flutter/webview_flutter.dart'
    show
        JavaScriptMode,
        NavigationDecision,
        NavigationDelegate,
        WebViewController,
        WebViewWidget;
import 'package:webview_flutter_windows/webview_flutter_windows.dart'
    show
        LoadingState,
        Webview,
        WebviewController,
        WebviewPopupWindowPolicy,
        WebviewValue;
import 'package:zikzak_inappwebview/zikzak_inappwebview.dart'
    show
        InAppWebView,
        InAppWebViewController,
        InAppWebViewSettings,
        NavigationAction,
        NavigationActionPolicy,
        URLRequest,
        UserPreferredContentMode,
        UserScript,
        UserScriptInjectionTime,
        WebUri;

typedef AssessmentMessageCallback = void Function(dynamic message);

class HtmlAssessmentWebView extends StatefulWidget {
  const HtmlAssessmentWebView({
    super.key,
    required this.url,
    required this.onMessage,
    required this.onError,
    this.savedSubmission,
  });

  final String url;
  final AssessmentMessageCallback onMessage;
  final ValueChanged<String> onError;
  final Map<String, dynamic>? savedSubmission;

  @override
  State<HtmlAssessmentWebView> createState() => _HtmlAssessmentWebViewState();
}

class _HtmlAssessmentWebViewState extends State<HtmlAssessmentWebView> {
  static const String _bridgeChannel = 'AssessmentBridge';
  static const String _bridgeScript = '''
(function () {
  if (window.__shobakiAssessmentBridge) return;
  window.__shobakiAssessmentBridge = true;
  window.ShobakiAssessment = window.ShobakiAssessment || {};
  window.ShobakiAssessment.reviewMode =
    window.ShobakiAssessment.reviewMode || false;
  window.ShobakiAssessment.submit = function (payload) {
    if (window.ShobakiAssessment.reviewMode) return false;
    var message = {
      source: 'shobaki_assessment',
      event: 'submit',
      payload: payload
    };
    try {
      if (window.chrome && window.chrome.webview) {
        window.chrome.webview.postMessage(message);
        return true;
      }
      if (window.zikzak_inappwebview &&
          window.zikzak_inappwebview.callHandler) {
        window.zikzak_inappwebview.callHandler(
          'AssessmentBridge',
          JSON.stringify(message)
        );
        return true;
      }
      if (window.AssessmentBridge) {
        window.AssessmentBridge.postMessage(JSON.stringify(message));
        return true;
      }
    } catch (error) {
      return false;
    }
    return false;
  };
})();
''';

  static const String _iosMobileLayoutScript = '''
(function () {
  var head = document.head || document.getElementsByTagName('head')[0];
  if (!head) return;
  var meta = document.querySelector('meta[name="viewport"]');
  if (!meta) {
    meta = document.createElement('meta');
    meta.name = 'viewport';
    head.appendChild(meta);
  }
  meta.setAttribute(
    'content',
    'width=device-width, initial-scale=1.0, viewport-fit=cover, shrink-to-fit=no'
  );
  if (document.getElementById('shobaki-ios-mobile-fit')) return;
  var style = document.createElement('style');
  style.id = 'shobaki-ios-mobile-fit';
  style.textContent =
    'html, body {' +
    '  width: 100% !important;' +
    '  max-width: 100vw !important;' +
    '  overflow-x: hidden !important;' +
    '  -webkit-text-size-adjust: 100%;' +
    '}' +
    '.workspace, .hero-grid, .mcq-grid, .svg-grid-3 {' +
    '  max-width: 100% !important;' +
    '}' +
    '.workspace > *, .hero-inner > *, .hero-grid > *, .q-card, .mcq-grid > *, .svg-grid-3 > * {' +
    '  min-width: 0 !important;' +
    '  max-width: 100% !important;' +
    '}' +
    '.katex-display {' +
    '  max-width: 100% !important;' +
    '  overflow-x: auto !important;' +
    '  overflow-y: hidden !important;' +
    '  -webkit-overflow-scrolling: touch;' +
    '  padding: 2px 0;' +
    '}' +
    '.q-card .katex {' +
    '  white-space: normal !important;' +
    '  max-width: 100% !important;' +
    '}' +
    '.katex-display .katex {' +
    '  white-space: nowrap !important;' +
    '}' +
    '.q-card p, .q-card .ar-text, .q-card .en-text, .q-card .prompt-ar, .q-card .prompt-en, .explanation-body, .exp-body {' +
    '  overflow-wrap: anywhere;' +
    '  word-wrap: break-word;' +
    '  max-width: 100%;' +
    '}' +
    '.data-table-wrap, .source-table-wrap {' +
    '  max-width: 100% !important;' +
    '  overflow-x: auto !important;' +
    '  -webkit-overflow-scrolling: touch;' +
    '}' +
    'svg, img {' +
    '  max-width: 100% !important;' +
    '  height: auto;' +
    '}';
  head.appendChild(style);
})();
''';

  String? get _savedSubmissionScript {
    final submission = widget.savedSubmission;
    if (submission == null) return null;
    return '''
(function () {
  var api = window.ShobakiAssessment = window.ShobakiAssessment || {};
  var saved = ${jsonEncode(submission)};
  api.savedSubmission = saved;
  api.reviewMode = true;
  window.dispatchEvent(new CustomEvent(
    'shobaki-assessment-restore',
    { detail: saved }
  ));
})();
''';
  }

  late final Uri _assessmentUri;
  WebViewController? _androidController;
  WebviewController? _windowsController;
  InAppWebViewSettings? _appleSettings;
  UnmodifiableListView<UserScript>? _appleScripts;
  StreamSubscription<dynamic>? _windowsMessageSubscription;
  StreamSubscription<dynamic>? _windowsLoadingSubscription;
  StreamSubscription<dynamic>? _windowsErrorSubscription;
  bool _isLoading = true;
  bool _hasLoaded = false;
  String? _initializationError;

  bool get _usesAppleInAppWebView => Platform.isMacOS || Platform.isIOS;

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      _initializationError = 'رابط الاختبار غير صالح';
      _isLoading = false;
      return;
    }
    _assessmentUri = uri;

    if (Platform.isWindows) {
      unawaited(_initializeWindows());
    } else if (Platform.isAndroid) {
      unawaited(_initializeAndroid());
    } else if (_usesAppleInAppWebView) {
      _appleSettings = InAppWebViewSettings(
        javaScriptEnabled: true,
        useShouldOverrideUrlLoading: true,
        supportZoom: true,
        preferredContentMode: Platform.isIOS
            ? UserPreferredContentMode.MOBILE
            : UserPreferredContentMode.RECOMMENDED,
        minimumZoomScale: 1.0,
        maximumZoomScale: 3.0,
        pageZoom: 1.0,
        bouncesHorizontally: Platform.isIOS ? false : null,
        allowsInlineMediaPlayback: true,
      );
      _appleScripts = UnmodifiableListView<UserScript>([
        UserScript(
          source: _bridgeScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
        if (Platform.isIOS)
          UserScript(
            source: _iosMobileLayoutScript,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
          ),
      ]);
    } else {
      _initializationError = 'عرض الاختبارات غير مدعوم على هذا الجهاز';
      _isLoading = false;
    }
  }

  Future<void> _initializeAndroid() async {
    try {
      final controller = WebViewController();
      _androidController = controller;
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        _bridgeChannel,
        onMessageReceived: (message) => widget.onMessage(message.message),
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
            unawaited(_injectAndroidBridge(controller));
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() {
                _isLoading = false;
                _hasLoaded = true;
              });
            }
            unawaited(_restoreAndroidPage(controller));
          },
          onNavigationRequest: (request) {
            if (!request.isMainFrame || _isAllowedNavigation(request.url)) {
              return NavigationDecision.navigate;
            }
            projectLogger.w('Assessment navigation prevented: ${request.url}');
            return NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == false) return;
            _reportError('تعذر تحميل الاختبار (${error.errorCode})');
          },
        ),
      );
      await controller.loadRequest(_assessmentUri);
    } catch (error, stackTrace) {
      projectLogger.e(
        'Assessment WebView initialization failed: $error\n$stackTrace',
      );
      _reportError('تعذر تهيئة عرض الاختبار');
    }
  }

  Future<void> _injectAndroidBridge(WebViewController controller) async {
    try {
      await controller.runJavaScript(_bridgeScript);
    } catch (error) {
      projectLogger.w('Assessment bridge injection failed: $error');
    }
  }

  Future<void> _restoreAndroidPage(WebViewController controller) async {
    await _injectAndroidBridge(controller);
    final script = _savedSubmissionScript;
    if (script == null) return;
    try {
      await controller.runJavaScript(script);
    } catch (error, stackTrace) {
      projectLogger.e('Could not restore saved assessment: $error\n$stackTrace');
      _reportError('تعذر استعادة إجاباتك المحفوظة');
    }
  }

  Future<void> _initializeWindows() async {
    final controller = WebviewController();
    _windowsController = controller;
    try {
      await ensureWebview2Environment();
      await controller.initialize();
      await controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      await controller.addScriptToExecuteOnDocumentCreated(_bridgeScript);
      _windowsMessageSubscription = controller.webMessage.listen(
        widget.onMessage,
        onError: (Object error, StackTrace stackTrace) {
          projectLogger.e(
            'Assessment bridge stream failed: $error\n$stackTrace',
          );
          _reportError('تعذر استقبال إجابات الاختبار');
        },
      );
      _windowsLoadingSubscription = controller.loadingState.listen(
        (state) {
          if (!mounted) return;
          setState(() {
            _isLoading = state != LoadingState.navigationCompleted;
            _hasLoaded |= state == LoadingState.navigationCompleted;
          });
          if (state == LoadingState.navigationCompleted) {
            unawaited(_restoreWindowsPage(controller));
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          projectLogger.e(
            'Assessment loading stream failed: $error\n$stackTrace',
          );
        },
      );
      _windowsErrorSubscription = controller.onLoadError.listen(
        (status) => _reportError('تعذر تحميل الاختبار (${status.name})'),
      );
      await controller.loadUrl(widget.url);
    } catch (error, stackTrace) {
      projectLogger.e(
        'Assessment WebView initialization failed: $error\n$stackTrace',
      );
      _reportError('تعذر تهيئة عرض الاختبار');
    }
  }

  void _onAppleWebViewCreated(InAppWebViewController controller) {
    controller.addJavaScriptHandler(
      handlerName: _bridgeChannel,
      callback: (arguments) =>
          widget.onMessage(arguments.isNotEmpty ? arguments.first : null),
    );
    unawaited(_loadAppleUrl(controller));
  }

  Future<void> _loadAppleUrl(InAppWebViewController controller) async {
    try {
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri(widget.url)));
    } catch (error, stackTrace) {
      projectLogger.e('Assessment page load failed: $error\n$stackTrace');
      _reportError('تعذر تحميل الاختبار');
    }
  }

  Future<void> _restoreWindowsPage(WebviewController controller) async {
    final script = _savedSubmissionScript;
    if (script == null) return;
    try {
      await controller.executeScript(script);
    } catch (error, stackTrace) {
      projectLogger.e('Could not restore saved assessment: $error\n$stackTrace');
      _reportError('تعذر استعادة إجاباتك المحفوظة');
    }
  }

  Future<void> _restoreApplePage(InAppWebViewController controller) async {
    if (Platform.isIOS) {
      try {
        await controller.evaluateJavascript(source: _iosMobileLayoutScript);
      } catch (error) {
        projectLogger.w('Assessment iOS layout adjustment failed: $error');
      }
    }
    final script = _savedSubmissionScript;
    if (script == null) return;
    try {
      await controller.evaluateJavascript(source: script);
    } catch (error, stackTrace) {
      projectLogger.e('Could not restore saved assessment: $error\n$stackTrace');
      _reportError('تعذر استعادة إجاباتك المحفوظة');
    }
  }

  NavigationActionPolicy _onAppleNavigation(NavigationAction action) {
    if (action.isForMainFrame != true) return NavigationActionPolicy.ALLOW;
    final url = action.request.url?.toString() ?? '';
    if (_isAllowedNavigation(url)) return NavigationActionPolicy.ALLOW;
    projectLogger.w('Assessment navigation prevented: $url');
    return NavigationActionPolicy.CANCEL;
  }

  bool _isAllowedNavigation(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return false;
    if (uri.scheme == 'about') return true;
    return uri.scheme == 'https' && uri.host == _assessmentUri.host;
  }

  void _reportError(String message) {
    if (mounted) {
      setState(() {
        _initializationError = message;
        _isLoading = false;
      });
    }
    widget.onError(message);
  }

  @override
  void dispose() {
    _windowsMessageSubscription?.cancel();
    _windowsLoadingSubscription?.cancel();
    _windowsErrorSubscription?.cancel();
    final controller = _windowsController;
    if (controller != null) {
      unawaited(_disposeWindowsController(controller));
    }
    super.dispose();
  }

  Future<void> _disposeWindowsController(WebviewController controller) async {
    try {
      await controller.dispose();
    } catch (error) {
      projectLogger.w('Assessment WebView disposal failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initializationError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 40),
              const SizedBox(height: 12),
              Text(_initializationError!, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    Widget webView;
    if (_usesAppleInAppWebView &&
        _appleSettings != null &&
        _appleScripts != null) {
      webView = InAppWebView(
        initialSettings: _appleSettings,
        initialUserScripts: _appleScripts,
        onWebViewCreated: _onAppleWebViewCreated,
        onLoadStart: (_, __) {
          if (mounted) setState(() => _isLoading = true);
        },
        onLoadStop: (controller, _) async {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _hasLoaded = true;
            });
          }
          await _restoreApplePage(controller);
        },
        onReceivedError: (_, request, error) {
          if (request.isForMainFrame == false) return;
          _reportError('تعذر تحميل الاختبار (${error.description})');
        },
        shouldOverrideUrlLoading: (_, action) async =>
            _onAppleNavigation(action),
      );
    } else if (Platform.isWindows && _windowsController != null) {
      final controller = _windowsController!;
      webView = ValueListenableBuilder<WebviewValue>(
        valueListenable: controller,
        builder: (_, __, ___) => Webview(controller),
      );
    } else if (Platform.isAndroid && _androidController != null) {
      webView = WebViewWidget(controller: _androidController!);
    } else {
      webView = const SizedBox.expand();
    }

    return Stack(
      children: [
        Positioned.fill(child: webView),
        if (_isLoading && !_hasLoaded)
          const Positioned.fill(
            child: ColoredBox(
              color: Colors.white,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }
}
