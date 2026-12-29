import 'package:flutter/foundation.dart';

class ApiConfig {
  static const _compileOverride = String.fromEnvironment('TASKMIND_API_URL');
  static String _runtimeOverride = '';

  static void setRuntimeOverride(String url) {
    _runtimeOverride = url.trim();
  }

  static bool shouldMigrateLegacyBackendUrl(String url) {
    if (!kReleaseMode ||
        _compileOverride.trim().isEmpty ||
        url.trim().isEmpty) {
      return false;
    }

    final normalized = url.trim().replaceAll(r'\://', '://');
    final host = Uri.tryParse(normalized)?.host.toLowerCase();
    return host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '10.0.2.2' ||
        host == '192.168.1.171';
  }

  static String get baseUrl {
    if (_runtimeOverride.isNotEmpty) {
      return _runtimeOverride.trim().replaceAll(r'\://', '://');
    }
    if (_compileOverride.isNotEmpty) {
      // PowerShell does not use backslash to escape a URL scheme. Accept the
      // commonly copied `http\://host:port` dart-define form as well.
      return _compileOverride.trim().replaceAll(r'\://', '://');
    }
    if (kIsWeb) return '/';
    switch (defaultTargetPlatform) {
      // The Android app runs on the phone, so localhost would point at the
      // phone itself. Keep this aligned with the development PC's Wi-Fi IP;
      // change the URL in Settings if the PC receives a different address.
      case TargetPlatform.android:
        return 'http://192.168.1.171:8000';
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return 'http://localhost:8000';
    }
  }
}
