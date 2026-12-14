enum WorkflowExecutionStatus {
  pending('pending', 'Pending'),
  running('running', 'Running'),
  completed('completed', 'Completed'),
  failed('failed', 'Failed'),
  cancelled('cancelled', 'Cancelled');

  const WorkflowExecutionStatus(this.value, this.label);
  final String value;
  final String label;

  static WorkflowExecutionStatus fromValue(String value) =>
      WorkflowExecutionStatus.values
          .firstWhere((s) => s.value == value, orElse: () => WorkflowExecutionStatus.pending);
}

class WorkflowExecutionStepResult {
  const WorkflowExecutionStepResult({
    required this.step,
    required this.action,
    required this.status,
    this.message,
    this.screenshot,
    this.durationMs,
  });

  final int step;
  final String action;
  final String status;
  final String? message;
  final String? screenshot;
  final int? durationMs;

  factory WorkflowExecutionStepResult.fromJson(Map<String, dynamic> json) =>
      WorkflowExecutionStepResult(
        step: json['step'] as int,
        action: json['action'] as String,
        status: json['status'] as String,
        message: json['message'] as String?,
        screenshot: json['screenshot'] as String?,
        durationMs: json['duration_ms'] as int?,
      );
}

class WorkflowExecution {
  const WorkflowExecution({
    required this.id,
    required this.workflowId,
    required this.status,
    required this.variables,
    required this.currentStep,
    required this.totalSteps,
    this.errorMessage,
    this.errorStep,
    required this.startedAt,
    this.completedAt,
    required this.stepResults,
  });

  final int id;
  final int workflowId;
  final WorkflowExecutionStatus status;
  final Map<String, dynamic> variables;
  final int currentStep;
  final int totalSteps;
  final String? errorMessage;
  final int? errorStep;
  final DateTime startedAt;
  final DateTime? completedAt;
  final List<WorkflowExecutionStepResult> stepResults;

  factory WorkflowExecution.fromJson(Map<String, dynamic> json) => WorkflowExecution(
        id: json['id'] as int,
        workflowId: json['workflow_id'] as int,
        status: WorkflowExecutionStatus.fromValue(json['status'] as String),
        variables: Map<String, dynamic>.from(json['variables'] as Map? ?? const {}),
        currentStep: json['current_step'] as int,
        totalSteps: json['total_steps'] as int,
        errorMessage: json['error_message'] as String?,
        errorStep: json['error_step'] as int?,
        startedAt: DateTime.parse(json['started_at'] as String),
        completedAt: json['completed_at'] == null
            ? null
            : DateTime.parse(json['completed_at'] as String),
        stepResults: (json['step_results'] as List<dynamic>?)
            ?.map((r) => WorkflowExecutionStepResult.fromJson(r as Map<String, dynamic>))
            .toList(growable: false) ??
            const [],
      );

  bool get isFinished =>
      status == WorkflowExecutionStatus.completed ||
      status == WorkflowExecutionStatus.failed ||
      status == WorkflowExecutionStatus.cancelled;

  double get progress => totalSteps > 0 ? currentStep / totalSteps : 0;
}

class WorkflowExecutionSummary {
  const WorkflowExecutionSummary({
    required this.id,
    required this.workflowId,
    required this.workflowName,
    required this.status,
    required this.startedAt,
    this.completedAt,
  });

  final int id;
  final int workflowId;
  final String workflowName;
  final WorkflowExecutionStatus status;
  final DateTime startedAt;
  final DateTime? completedAt;

  factory WorkflowExecutionSummary.fromJson(Map<String, dynamic> json) =>
      WorkflowExecutionSummary(
        id: json['id'] as int,
        workflowId: json['workflow_id'] as int,
        workflowName: json['workflow_name'] as String,
        status: WorkflowExecutionStatus.fromValue(json['status'] as String),
        startedAt: DateTime.parse(json['started_at'] as String),
        completedAt: json['completed_at'] == null
            ? null
            : DateTime.parse(json['completed_at'] as String),
      );
}
