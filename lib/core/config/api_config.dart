import 'package:flutter/foundation.dart';

class ApiConfig {
  static const _override = String.fromEnvironment('TASKMIND_API_URL');
  static String get baseUrl {
    if (_override.isNotEmpty) {
      // PowerShell does not use backslash to escape a URL scheme. Accept the
      // commonly copied `http\://host:port` dart-define form as well.
      return _override.trim().replaceAll(r'\://', '://');
    }
    if (kIsWeb) return '/';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android: return 'http://192.168.1.153:8000';
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia: return 'http://localhost:8000';
    }
  }
}
