import 'package:flutter/material.dart';

import '../../models/workflow.dart';

class WorkflowStepTile extends StatelessWidget {
  const WorkflowStepTile({super.key, required this.step});

  final WorkflowStep step;

  @override
  Widget build(BuildContext context) {
    final targetDescription =
        step.targetRole == null || step.targetRole!.isEmpty
        ? step.target
        : '${step.target} (${step.targetRole})';
    final icon = switch (step.action) {
      WorkflowAction.click => Icons.ads_click_rounded,
      WorkflowAction.input => Icons.keyboard_rounded,
      WorkflowAction.scroll => Icons.swap_vert_rounded,
      WorkflowAction.navigate => Icons.language_rounded,
    };
    final description = switch (step.action) {
      WorkflowAction.click => 'Click $targetDescription',
      WorkflowAction.input => 'Enter “${step.value}” in ${step.target}',
      WorkflowAction.scroll =>
        'Scroll ${step.direction ?? 'down'}${step.distance == null ? '' : ' · ${step.distance}px'}',
      WorkflowAction.navigate => 'Navigate to ${step.url}',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${step.order}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.action.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (step.expectedResult != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Verify: ${step.expectedResult!['type']} ${step.expectedResult!['target'] ?? ''}'
                        .trim(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
