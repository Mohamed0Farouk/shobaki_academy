import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shobaki_academy/services/statics.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

// WebView2 shares its profile across controllers; use a writable app-data path.
bool _environmentConfigured = false;

Future<void> ensureWebview2Environment() async {
  if (_environmentConfigured) return;
  try {
    final support = await getApplicationSupportDirectory();
    final userData = Directory(
      '${support.path}${Platform.pathSeparator}WebView2',
    );
    if (!await userData.exists()) {
      await userData.create(recursive: true);
    }
    await WebviewController.initializeEnvironment(userDataPath: userData.path);
    _environmentConfigured = true;
  } on PlatformException catch (error) {
    _environmentConfigured = true;
    // A concurrent controller can report that the shared environment exists.
    projectLogger.w('WebView2 environment already configured: ${error.message}');
  } catch (error, stackTrace) {
    projectLogger.e('WebView2 environment setup failed: $error\n$stackTrace');
  }
}
