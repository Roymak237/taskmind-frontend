enum NativeAndroidTeachingSessionStatus {
  pending('pending', 'Pending'),
  recording('recording', 'Recording'),
  paused('paused', 'Paused'),
  finished('finished', 'Finished'),
  error('error', 'Error');

  const NativeAndroidTeachingSessionStatus(this.value, this.label);
  final String value;
  final String label;

  static NativeAndroidTeachingSessionStatus fromValue(String value) =>
      NativeAndroidTeachingSessionStatus.values
          .firstWhere((s) => s.value == value, orElse: () => NativeAndroidTeachingSessionStatus.pending);
}

class NativeAndroidTeachingSession {
  const NativeAndroidTeachingSession({
    required this.id,
    required this.status,
    required this.packageName,
    this.activity,
    required this.consentConfirmed,
    required this.targetContext,
    required this.startedAt,
    this.endedAt,
  });

  final int id;
  final NativeAndroidTeachingSessionStatus status;
  final String packageName;
  final String? activity;
  final bool consentConfirmed;
  final Map<String, dynamic> targetContext;
  final DateTime startedAt;
  final DateTime? endedAt;

  factory NativeAndroidTeachingSession.fromJson(Map<String, dynamic> json) => NativeAndroidTeachingSession(
        id: json['id'] as int,
        status: NativeAndroidTeachingSessionStatus.fromValue(json['status'] as String),
        packageName: json['package'] as String,
        activity: json['activity'] as String?,
        consentConfirmed: json['consent_confirmed'] as bool? ?? false,
        targetContext: Map<String, dynamic>.from(json['target_context'] as Map? ?? const {}),
        startedAt: DateTime.parse(json['started_at'] as String),
        endedAt: json['ended_at'] == null ? null : DateTime.parse(json['ended_at'] as String),
      );

  NativeAndroidTeachingSession copyWith({
    int? id,
    NativeAndroidTeachingSessionStatus? status,
    String? packageName,
    String? activity,
    bool? consentConfirmed,
    Map<String, dynamic>? targetContext,
    DateTime? startedAt,
    DateTime? endedAt,
  }) => NativeAndroidTeachingSession(
        id: id ?? this.id,
        status: status ?? this.status,
        packageName: packageName ?? this.packageName,
        activity: activity ?? this.activity,
        consentConfirmed: consentConfirmed ?? this.consentConfirmed,
        targetContext: targetContext ?? this.targetContext,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt ?? this.endedAt,
      );
}

class NativeAndroidTeachingEvent {
  const NativeAndroidTeachingEvent({
    required this.id,
    required this.sessionId,
    required this.sequence,
    required this.timestamp,
    required this.eventType,
    this.action,
    this.packageName,
    this.activity,
    this.viewClass,
    this.viewText,
    this.viewContentDesc,
    this.viewResourceId,
    this.viewBounds,
    this.inputText,
    this.inputType,
    required this.isSensitive,
    required this.rawEvent,
  });

  final int id;
  final int sessionId;
  final int sequence;
  final DateTime timestamp;
  final String eventType;
  final String? action;
  final String? packageName;
  final String? activity;
  final String? viewClass;
  final String? viewText;
  final String? viewContentDesc;
  final String? viewResourceId;
  final Map<String, dynamic>? viewBounds;
  final String? inputText;
  final String? inputType;
  final bool isSensitive;
  final Map<String, dynamic> rawEvent;

  factory NativeAndroidTeachingEvent.fromJson(Map<String, dynamic> json) => NativeAndroidTeachingEvent(
        id: json['id'] as int,
        sessionId: json['session_id'] as int,
        sequence: json['sequence'] as int,
        timestamp: DateTime.parse(json['timestamp'] as String),
        eventType: json['event_type'] as String,
        action: json['action'] as String?,
        packageName: json['package'] as String?,
        activity: json['activity'] as String?,
        viewClass: json['view_class'] as String?,
        viewText: json['view_text'] as String?,
        viewContentDesc: json['view_content_desc'] as String?,
        viewResourceId: json['view_resource_id'] as String?,
        viewBounds: json['view_bounds'] as Map<String, dynamic>?,
        inputText: json['input_text'] as String?,
        inputType: json['input_type'] as String?,
        isSensitive: json['is_sensitive'] as bool? ?? false,
        rawEvent: Map<String, dynamic>.from(json['raw_event'] as Map? ?? const {}),
      );
}

class NativeAndroidTeachingSessionSummary {
  const NativeAndroidTeachingSessionSummary({
    required this.id,
    required this.packageName,
    this.activity,
    required this.status,
    required this.startedAt,
    this.endedAt,
  });

  final int id;
  final String packageName;
  final String? activity;
  final NativeAndroidTeachingSessionStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;

  factory NativeAndroidTeachingSessionSummary.fromJson(Map<String, dynamic> json) => NativeAndroidTeachingSessionSummary(
        id: json['id'] as int,
        packageName: json['package'] as String,
        activity: json['activity'] as String?,
        status: NativeAndroidTeachingSessionStatus.fromValue(json['status'] as String),
        startedAt: DateTime.parse(json['started_at'] as String),
        endedAt: json['ended_at'] == null ? null : DateTime.parse(json['ended_at'] as String),
      );
}
