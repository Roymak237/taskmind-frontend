import 'package:flutter/foundation.dart';

import 'workflow.dart';

@immutable
class WorkflowDraft {
  const WorkflowDraft({
    required this.id,
    required this.sessionId,
    required this.status,
    required this.platform,
    required this.name,
    required this.applicationName,
    required this.steps,
    required this.report,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.workflowId,
  });

  final int id;
  final String sessionId;
  final String status;
  final String name;
  final String? description;
  final WorkflowPlatform platform;
  final String applicationName;
  final List<InferredStep> steps;
  final Map<String, dynamic> report;
  final int? workflowId;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory WorkflowDraft.fromJson(Map<String, dynamic> json) => WorkflowDraft(
    id: json['id'] as int,
    sessionId: json['session_id'] as String,
    status: json['status'] as String,
    name: json['name'] as String,
    description: json['description'] as String?,
    platform: WorkflowPlatform.fromValue(json['platform'] as String),
    applicationName: json['application_name'] as String,
    steps: (json['steps'] as List<dynamic>)
        .map((step) => InferredStep.fromJson(step as Map<String, dynamic>))
        .toList(growable: false),
    report: Map<String, dynamic>.from(json['report'] as Map),
    workflowId: json['workflow_id'] as int?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );

  WorkflowDraft copyWith({
    String? name,
    String? description,
    WorkflowPlatform? platform,
    String? applicationName,
    List<InferredStep>? steps,
  }) => WorkflowDraft(
    id: id,
    sessionId: sessionId,
    status: status,
    name: name ?? this.name,
    description: description ?? this.description,
    platform: platform ?? this.platform,
    applicationName: applicationName ?? this.applicationName,
    steps: steps ?? this.steps,
    report: report,
    workflowId: workflowId,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  Map<String, dynamic> toUpdateJson() => {
    'name': name,
    'description': description,
    'platform': platform.value,
    'application_name': applicationName,
    'steps': steps.map((step) => step.toJson()).toList(),
    'report': report,
  };
}

@immutable
class InferredStep {
  const InferredStep({
    required this.stepKey,
    required this.order,
    required this.action,
    required this.isVariable,
    required this.sourceEventIds,
    required this.confidence,
    this.target,
    this.targetRole,
    this.targetLabel,
    this.value,
    this.observedValue,
    this.variableName,
    this.direction,
    this.distance,
    this.url,
    this.eventSequence,
    this.eventTimestamp,
    this.pageUrl,
    this.reviewReason,
    this.expectedResult,
  });

  final String stepKey;
  final int order;
  final WorkflowAction action;
  final String? target;
  final String? targetRole;
  final String? targetLabel;
  final String? value;
  final String? observedValue;
  final String? variableName;
  final bool isVariable;
  final String? direction;
  final int? distance;
  final String? url;
  final List<String> sourceEventIds;
  final int? eventSequence;
  final DateTime? eventTimestamp;
  final String? pageUrl;
  final double confidence;
  final String? reviewReason;
  final Map<String, dynamic>? expectedResult;

  factory InferredStep.fromJson(Map<String, dynamic> json) => InferredStep(
    stepKey: json['step_key'] as String,
    order: json['order'] as int,
    action: WorkflowAction.fromValue(json['action'] as String),
    target: json['target'] as String?,
    targetRole: json['target_role'] as String?,
    targetLabel: json['target_label'] as String?,
    value: json['value'] as String?,
    observedValue: json['observed_value'] as String?,
    variableName: json['variable_name'] as String?,
    isVariable: json['is_variable'] as bool? ?? false,
    direction: json['direction'] as String?,
    distance: json['distance'] as int?,
    url: json['url'] as String?,
    sourceEventIds: (json['source_event_ids'] as List<dynamic>? ?? const [])
        .map((id) => id.toString())
        .toList(growable: false),
    eventSequence: json['event_sequence'] as int?,
    eventTimestamp: json['event_timestamp'] == null
        ? null
        : DateTime.parse(json['event_timestamp'] as String),
    pageUrl: json['page_url'] as String?,
    confidence: (json['confidence'] as num).toDouble(),
    reviewReason: json['review_reason'] as String?,
    expectedResult: json['expected_result'] == null
        ? null
        : Map<String, dynamic>.from(json['expected_result'] as Map),
  );

  InferredStep copyWith({
    int? order,
    WorkflowAction? action,
    String? target,
    String? targetRole,
    String? targetLabel,
    String? value,
    String? observedValue,
    String? variableName,
    bool clearVariableName = false,
    bool? isVariable,
    String? direction,
    int? distance,
    String? url,
    String? reviewReason,
    Map<String, dynamic>? expectedResult,
    bool clearExpectedResult = false,
  }) => InferredStep(
    stepKey: stepKey,
    order: order ?? this.order,
    action: action ?? this.action,
    target: target ?? this.target,
    targetRole: targetRole ?? this.targetRole,
    targetLabel: targetLabel ?? this.targetLabel,
    value: value ?? this.value,
    observedValue: observedValue ?? this.observedValue,
    variableName: clearVariableName ? null : variableName ?? this.variableName,
    isVariable: isVariable ?? this.isVariable,
    direction: direction ?? this.direction,
    distance: distance ?? this.distance,
    url: url ?? this.url,
    sourceEventIds: sourceEventIds,
    eventSequence: eventSequence,
    eventTimestamp: eventTimestamp,
    pageUrl: pageUrl,
    confidence: confidence,
    reviewReason: reviewReason ?? this.reviewReason,
    expectedResult: clearExpectedResult
        ? null
        : expectedResult ?? this.expectedResult,
  );

  Map<String, dynamic> toJson() => {
    'step_key': stepKey,
    'order': order,
    'action': action.value,
    'target': target,
    'target_role': targetRole,
    'target_label': targetLabel,
    'value': value,
    'observed_value': observedValue,
    'variable_name': variableName,
    'is_variable': isVariable,
    'direction': direction,
    'distance': distance,
    'url': url,
    'source_event_ids': sourceEventIds,
    'event_sequence': eventSequence,
    'event_timestamp': eventTimestamp?.toIso8601String(),
    'page_url': pageUrl,
    'confidence': confidence,
    'review_reason': reviewReason,
    'expected_result': expectedResult,
  };
}
