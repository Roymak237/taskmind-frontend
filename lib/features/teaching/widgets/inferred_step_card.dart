import 'package:flutter/material.dart';

import '../../../models/workflow.dart';
import '../../../models/workflow_draft.dart';

class InferredStepCard extends StatelessWidget {
  const InferredStepCard({
    super.key,
    required this.step,
    required this.index,
    required this.count,
    required this.canEdit,
    required this.supportsPostconditions,
    required this.onActionChanged,
    required this.onTargetChanged,
    required this.onInputChanged,
    required this.onVariableChanged,
    required this.onVariableNameChanged,
    required this.onDirectionChanged,
    required this.onDistanceChanged,
    required this.onUrlChanged,
    required this.onExpectedResultChanged,
    required this.onMove,
    required this.onRemove,
  });

  final InferredStep step;
  final int index;
  final int count;
  final bool canEdit;
  final bool supportsPostconditions;
  final ValueChanged<WorkflowAction> onActionChanged;
  final ValueChanged<String> onTargetChanged;
  final ValueChanged<String> onInputChanged;
  final ValueChanged<bool> onVariableChanged;
  final ValueChanged<String> onVariableNameChanged;
  final ValueChanged<String> onDirectionChanged;
  final ValueChanged<int> onDistanceChanged;
  final ValueChanged<String> onUrlChanged;
  final ValueChanged<Map<String, dynamic>?> onExpectedResultChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey(step.stepKey),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 15, child: Text('${index + 1}')),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    step.action.label,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (canEdit) ...[
                  IconButton(
                    tooltip: 'Move up',
                    onPressed: index == 0 ? null : () => onMove(-1),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Move down',
                    onPressed: index == count - 1 ? null : () => onMove(1),
                    icon: const Icon(Icons.arrow_downward),
                  ),
                  IconButton(
                    tooltip: 'Remove step',
                    onPressed: onRemove,
                    icon: Icon(Icons.delete_outline, color: colors.error),
                  ),
                ],
              ],
            ),
            if (step.eventSequence != null)
              Text(
                'Evidence: event ${step.eventSequence}${step.eventTimestamp == null ? '' : ' · ${step.eventTimestamp!.toLocal()}'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (step.pageUrl != null)
              Text(
                step.pageUrl!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<WorkflowAction>(
              initialValue: step.action,
              decoration: const InputDecoration(labelText: 'Action'),
              items: WorkflowAction.values
                  .map(
                    (action) => DropdownMenuItem(
                      value: action,
                      child: Text(action.label),
                    ),
                  )
                  .toList(),
              onChanged: !canEdit
                  ? null
                  : (action) {
                      if (action != null) onActionChanged(action);
                    },
            ),
            if (step.action != WorkflowAction.navigate)
              TextFormField(
                key: ValueKey('${step.stepKey}-target'),
                initialValue: step.target ?? '',
                enabled: canEdit,
                decoration: InputDecoration(
                  labelText: 'Target',
                  helperText: step.targetRole == null
                      ? null
                      : 'Role: ${step.targetRole}',
                ),
                onChanged: canEdit ? onTargetChanged : null,
              ),
            if (step.action == WorkflowAction.input) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: step.isVariable,
                onChanged: canEdit
                    ? (value) => onVariableChanged(value ?? false)
                    : null,
                title: const Text('Use this input as a variable'),
                subtitle: Text(
                  step.isVariable
                      ? 'Observed value: ${step.observedValue ?? ''}'
                      : 'Observed value is kept as a fixed value.',
                ),
              ),
              if (step.isVariable)
                TextFormField(
                  key: ValueKey('${step.stepKey}-variable'),
                  initialValue: step.variableName ?? '',
                  enabled: canEdit,
                  decoration: const InputDecoration(
                    labelText: 'Variable name',
                    prefixText: '{{',
                  ),
                  onChanged: canEdit ? onVariableNameChanged : null,
                )
              else
                TextFormField(
                  key: ValueKey('${step.stepKey}-value'),
                  initialValue: step.value ?? '',
                  enabled: canEdit,
                  decoration: const InputDecoration(labelText: 'Input value'),
                  onChanged: canEdit ? onInputChanged : null,
                ),
            ],
            if (step.action == WorkflowAction.scroll) ...[
              DropdownButtonFormField<String>(
                initialValue: step.direction ?? 'down',
                decoration: const InputDecoration(labelText: 'Direction'),
                items: const ['up', 'down', 'left', 'right']
                    .map(
                      (direction) => DropdownMenuItem(
                        value: direction,
                        child: Text(direction),
                      ),
                    )
                    .toList(),
                onChanged: !canEdit
                    ? null
                    : (direction) {
                        if (direction != null) onDirectionChanged(direction);
                      },
              ),
              TextFormField(
                key: ValueKey('${step.stepKey}-distance'),
                initialValue: '${step.distance ?? 300}',
                enabled: canEdit,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Distance'),
                onChanged: canEdit
                    ? (value) {
                        final parsed = int.tryParse(value);
                        if (parsed != null && parsed > 0)
                          onDistanceChanged(parsed);
                      }
                    : null,
              ),
            ],
            if (step.action == WorkflowAction.navigate)
              TextFormField(
                key: ValueKey('${step.stepKey}-url'),
                initialValue: step.url ?? '',
                enabled: canEdit,
                decoration: const InputDecoration(labelText: 'Destination URL'),
                onChanged: canEdit ? onUrlChanged : null,
              ),
            if (supportsPostconditions) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: (step.expectedResult?['type'] as String?) ?? '',
                decoration: const InputDecoration(
                  labelText: 'Check after this step',
                  helperText:
                      'The run pauses as failed if this result is missing.',
                ),
                items: const [
                  DropdownMenuItem(
                    value: '',
                    child: Text('No additional check'),
                  ),
                  DropdownMenuItem(
                    value: 'visible',
                    child: Text('Text becomes visible'),
                  ),
                  DropdownMenuItem(
                    value: 'value_present',
                    child: Text('Input has a value'),
                  ),
                  DropdownMenuItem(
                    value: 'url_contains',
                    child: Text('URL contains text'),
                  ),
                  DropdownMenuItem(
                    value: 'element_count',
                    child: Text('Matching text count'),
                  ),
                ],
                onChanged: !canEdit
                    ? null
                    : (type) {
                        if (type == null || type.isEmpty) {
                          onExpectedResultChanged(null);
                        } else {
                          onExpectedResultChanged({
                            'type': type,
                            if (step.expectedResult?['target'] != null)
                              'target': step.expectedResult!['target'],
                          });
                        }
                      },
              ),
              if (step.expectedResult?['type'] != null &&
                  step.expectedResult?['type'] != 'value_present')
                TextFormField(
                  key: ValueKey('${step.stepKey}-expected-target'),
                  initialValue:
                      step.expectedResult?['target']?.toString() ?? '',
                  enabled: canEdit,
                  decoration: const InputDecoration(
                    labelText: 'Expected text or URL fragment',
                  ),
                  onChanged: canEdit
                      ? (value) => onExpectedResultChanged({
                          ...?step.expectedResult,
                          'target': value,
                        })
                      : null,
                ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  step.confidence < 0.6
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline,
                  size: 18,
                  color: step.confidence < 0.6 ? colors.error : colors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Rule evidence score (heuristic) ${(step.confidence * 100).round()}%',
                ),
              ],
            ),
            if (step.reviewReason != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  step.reviewReason!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
