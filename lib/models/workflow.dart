enum WorkflowPlatform {
  android('android', 'Android'),
  windows('windows', 'Windows'),
  browser('browser', 'Browser');

  const WorkflowPlatform(this.value, this.label);
  final String value;
  final String label;

  static WorkflowPlatform fromValue(String value) =>
      WorkflowPlatform.values.firstWhere(
        (platform) => platform.value == value,
        orElse: () => WorkflowPlatform.browser,
      );
}

enum WorkflowAction {
  click('click', 'Click'),
  input('input', 'Input text'),
  scroll('scroll', 'Scroll'),
  navigate('navigate', 'Navigate');

  const WorkflowAction(this.value, this.label);
  final String value;
  final String label;

  static WorkflowAction fromValue(String value) =>
      WorkflowAction.values.firstWhere(
        (action) => action.value == value,
        orElse: () => WorkflowAction.click,
      );
}

class WorkflowStep {
  const WorkflowStep({
    required this.order,
    required this.action,
    this.target,
    this.targetRole,
    this.targetLabel,
    this.value,
    this.variableName,
    this.direction,
    this.distance,
    this.url,
    this.expectedResult,
  });

  final int order;
  final WorkflowAction action;
  final String? target;
  final String? targetRole;
  final String? targetLabel;
  final String? value;
  final String? variableName;
  final String? direction;
  final int? distance;
  final String? url;
  final Map<String, dynamic>? expectedResult;

  factory WorkflowStep.fromJson(Map<String, dynamic> json) => WorkflowStep(
    order: json['order'] as int,
    action: WorkflowAction.fromValue(json['action'] as String),
    target: json['target'] as String?,
    targetRole: json['target_role'] as String?,
    targetLabel: json['target_label'] as String?,
    value: json['value'] as String?,
    variableName: json['variable_name'] as String?,
    direction: json['direction'] as String?,
    distance: json['distance'] as int?,
    url: json['url'] as String?,
    expectedResult: json['expected_result'] == null
        ? null
        : Map<String, dynamic>.from(json['expected_result'] as Map),
  );

  Map<String, dynamic> toJson() => {
    'order': order,
    'action': action.value,
    if (target != null && target!.isNotEmpty) 'target': target,
    if (targetRole != null && targetRole!.isNotEmpty) 'target_role': targetRole,
    if (targetLabel != null && targetLabel!.isNotEmpty)
      'target_label': targetLabel,
    if (value != null) 'value': value,
    if (variableName != null && variableName!.isNotEmpty)
      'variable_name': variableName,
    if (direction != null) 'direction': direction,
    if (distance != null) 'distance': distance,
    if (url != null && url!.isNotEmpty) 'url': url,
    if (expectedResult != null) 'expected_result': expectedResult,
  };
}

class Workflow {
  const Workflow({
    required this.id,
    required this.name,
    required this.platform,
    required this.applicationName,
    required this.status,
    required this.steps,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.lastExecutedAt,
  });

  final int id;
  final String name;
  final String? description;
  final WorkflowPlatform platform;
  final String applicationName;
  final String status;
  final List<WorkflowStep> steps;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastExecutedAt;

  factory Workflow.fromJson(Map<String, dynamic> json) => Workflow(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    platform: WorkflowPlatform.fromValue(json['platform'] as String),
    applicationName: json['application_name'] as String,
    status: json['status'] as String,
    steps: (json['steps'] as List<dynamic>)
        .map((step) => WorkflowStep.fromJson(step as Map<String, dynamic>))
        .toList(growable: false),
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
    lastExecutedAt: json['last_executed_at'] == null
        ? null
        : DateTime.parse(json['last_executed_at'] as String),
  );
}

class WorkflowFilter {
  const WorkflowFilter({this.search = '', this.platform});

  final String search;
  final WorkflowPlatform? platform;

  @override
  bool operator ==(Object other) =>
      other is WorkflowFilter &&
      other.search == search &&
      other.platform == platform;

  @override
  int get hashCode => Object.hash(search, platform);
}
