import 'package:flutter/material.dart';

import 'workflow.dart';

class AppSettings {
  const AppSettings({
    this.backendUrl = '',
    this.backendApiKey = '',
    this.defaultPlatform = WorkflowPlatform.browser,
    this.autoRedactSensitive = true,
    this.requireConsent = true,
    this.routineInsightsEnabled = false,
    this.phoneActivityInsightsEnabled = false,
    this.autoCleanupSessions = false,
    this.sessionRetentionDays = 30,
    this.themeMode = ThemeMode.system,
    this.compactMode = false,
  });

  final String backendUrl;
  final String backendApiKey;
  final WorkflowPlatform defaultPlatform;
  final bool autoRedactSensitive;
  final bool requireConsent;
  final bool routineInsightsEnabled;
  final bool phoneActivityInsightsEnabled;
  final bool autoCleanupSessions;
  final int sessionRetentionDays;
  final ThemeMode themeMode;
  final bool compactMode;

  AppSettings copyWith({
    String? backendUrl,
    String? backendApiKey,
    WorkflowPlatform? defaultPlatform,
    bool? autoRedactSensitive,
    bool? requireConsent,
    bool? routineInsightsEnabled,
    bool? phoneActivityInsightsEnabled,
    bool? autoCleanupSessions,
    int? sessionRetentionDays,
    ThemeMode? themeMode,
    bool? compactMode,
  }) => AppSettings(
    backendUrl: backendUrl ?? this.backendUrl,
    backendApiKey: backendApiKey ?? this.backendApiKey,
    defaultPlatform: defaultPlatform ?? this.defaultPlatform,
    autoRedactSensitive: autoRedactSensitive ?? this.autoRedactSensitive,
    requireConsent: requireConsent ?? this.requireConsent,
    routineInsightsEnabled:
        routineInsightsEnabled ?? this.routineInsightsEnabled,
    phoneActivityInsightsEnabled:
        phoneActivityInsightsEnabled ?? this.phoneActivityInsightsEnabled,
    autoCleanupSessions: autoCleanupSessions ?? this.autoCleanupSessions,
    sessionRetentionDays: sessionRetentionDays ?? this.sessionRetentionDays,
    themeMode: themeMode ?? this.themeMode,
    compactMode: compactMode ?? this.compactMode,
  );

  Map<String, dynamic> toJson() => {
    'backend_url': backendUrl,
    'backend_api_key': backendApiKey,
    'default_platform': defaultPlatform.value,
    'auto_redact_sensitive': autoRedactSensitive,
    'require_consent': requireConsent,
    'routine_insights_enabled': routineInsightsEnabled,
    'phone_activity_insights_enabled': phoneActivityInsightsEnabled,
    'auto_cleanup_sessions': autoCleanupSessions,
    'session_retention_days': sessionRetentionDays,
    'theme_mode': themeMode.name,
    'compact_mode': compactMode,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    backendUrl: json['backend_url'] as String? ?? '',
    backendApiKey: json['backend_api_key'] as String? ?? '',
    defaultPlatform: json['default_platform'] != null
        ? WorkflowPlatform.fromValue(json['default_platform'] as String)
        : WorkflowPlatform.browser,
    autoRedactSensitive: json['auto_redact_sensitive'] as bool? ?? true,
    requireConsent: json['require_consent'] as bool? ?? true,
    routineInsightsEnabled: json['routine_insights_enabled'] as bool? ?? false,
    phoneActivityInsightsEnabled:
        json['phone_activity_insights_enabled'] as bool? ?? false,
    autoCleanupSessions: json['auto_cleanup_sessions'] as bool? ?? false,
    sessionRetentionDays: json['session_retention_days'] as int? ?? 30,
    themeMode: _themeModeFromName(json['theme_mode'] as String?),
    compactMode: json['compact_mode'] as bool? ?? false,
  );

  static ThemeMode _themeModeFromName(String? name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
