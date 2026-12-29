class CommandInterpretResponse {
  const CommandInterpretResponse({
    required this.action,
    required this.target,
    required this.variables,
    required this.confidence,
    required this.matches,
    required this.rawText,
  });

  final String action;
  final String target;
  final Map<String, String> variables;
  final double confidence;
  final List<WorkflowMatch> matches;
  final String rawText;

  factory CommandInterpretResponse.fromJson(Map<String, dynamic> json) =>
      CommandInterpretResponse(
        action: json['action'] as String? ?? '',
        target: json['target'] as String? ?? '',
        variables: Map<String, String>.from(json['variables'] as Map? ?? const {}),
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
        matches: (json['matches'] as List?)
                ?.map((e) => WorkflowMatch.fromJson(e as Map<String, dynamic>))
                .toList(growable: false) ??
            const [],
        rawText: json['raw_text'] as String? ?? '',
      );
}

class WorkflowMatch {
  const WorkflowMatch({
    required this.workflowId,
    required this.name,
    required this.description,
    required this.platform,
    required this.matchScore,
    required this.missingVariables,
    required this.variables,
  });

  final int workflowId;
  final String name;
  final String description;
  final String platform;
  final double matchScore;
  final List<String> missingVariables;
  final Map<String, String> variables;

  factory WorkflowMatch.fromJson(Map<String, dynamic> json) => WorkflowMatch(
        workflowId: json['workflow_id'] as int,
        name: json['name'] as String,
        description: json['description'] as String,
        platform: json['platform'] as String,
        matchScore: (json['match_score'] as num?)?.toDouble() ?? 0.0,
        missingVariables:
            (json['missing_variables'] as List?)?.map((e) => e as String).toList(growable: false) ?? const [],
        variables: Map<String, String>.from(json['variables'] as Map? ?? const {}),
      );
}