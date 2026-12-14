import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow_execution.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_execution_repository.dart';
import '../../shared/widgets/date_label.dart';

class WorkflowExecutionProgressScreen extends ConsumerStatefulWidget {
  const WorkflowExecutionProgressScreen({super.key, required this.executionId});
  final int executionId;

  @override
  ConsumerState<WorkflowExecutionProgressScreen> createState() => _WorkflowExecutionProgressScreenState();
}

class _WorkflowExecutionProgressScreenState extends ConsumerState<WorkflowExecutionProgressScreen> {
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) ref.invalidate(executionDetailProvider(widget.executionId));
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
  }

  Future<void> _cancel() async {
    try {
      await ref.read(workflowExecutionRepositoryProvider).cancel(widget.executionId);
      if (mounted) ref.invalidate(executionDetailProvider(widget.executionId));
    } on WorkflowExecutionApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not cancel execution.')));
    }
  }

  IconData _statusIcon(WorkflowExecutionStatus status) {
    switch (status) {
      case WorkflowExecutionStatus.pending:
        return Icons.hourglass_empty_rounded;
      case WorkflowExecutionStatus.running:
        return Icons.autorenew_rounded;
      case WorkflowExecutionStatus.completed:
        return Icons.check_circle_rounded;
      case WorkflowExecutionStatus.failed:
        return Icons.error_rounded;
      case WorkflowExecutionStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }

  Color _statusColor(WorkflowExecutionStatus status) {
    switch (status) {
      case WorkflowExecutionStatus.pending:
      case WorkflowExecutionStatus.running:
        return Theme.of(context).colorScheme.primary;
      case WorkflowExecutionStatus.completed:
        return Colors.green;
      case WorkflowExecutionStatus.failed:
      case WorkflowExecutionStatus.cancelled:
        return Theme.of(context).colorScheme.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final execution = ref.watch(executionDetailProvider(widget.executionId));

    return Scaffold(
      appBar: AppBar(title: const Text('Execution progress')),
      body: execution.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _LoadError(message: error.toString(), onRetry: () => ref.invalidate(executionDetailProvider(widget.executionId))),
        data: (item) {
          if (item.isFinished) {
            _stopPolling();
          }
          return _buildContent(context, item);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, WorkflowExecution item) {
    final colors = Theme.of(context).colorScheme;
    final isRunning = item.status == WorkflowExecutionStatus.running;
    final isPending = item.status == WorkflowExecutionStatus.pending;
    final canCancel = isRunning || isPending;

    return SafeArea(child: LayoutBuilder(builder: (context, constraints) {
      final padding = constraints.maxWidth < 600 ? 16.0 : 28.0;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(padding, 16, padding, 32),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(_statusIcon(item.status), color: _statusColor(item.status), size: 32),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Execution ${item.id}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(item.status.label,
                    style: TextStyle(fontWeight: FontWeight.w700, color: _statusColor(item.status))),
              ])),
              if (canCancel)
                OutlinedButton.icon(onPressed: _cancel, icon: const Icon(Icons.cancel_rounded), label: const Text('Cancel')),
            ]),
            const SizedBox(height: 22),
            Card(child: Padding(padding: const EdgeInsets.all(22), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text('Progress', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                  Text('${item.currentStep} / ${item.totalSteps}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: colors.primary)),
                ]),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: item.progress, minHeight: 8),
                const SizedBox(height: 8),
                Text('${(item.progress * 100).round()}% complete',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).hintColor)),
                const SizedBox(height: 14),
                _InfoRow(label: 'Started', child: Text(dateLabel(item.startedAt))),
                if (item.completedAt != null)
                  _InfoRow(label: 'Completed', child: Text(dateLabel(item.completedAt!))),
                if (item.variables.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Variables', style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final entry in item.variables.entries)
                      Chip(label: Text('${entry.key}=${entry.value}')),
                  ]),
                ],
                if (item.errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(width: double.infinity, padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: colors.errorContainer, borderRadius: BorderRadius.circular(14)),
                    child: Text('Error: ${item.errorMessage}', style: TextStyle(color: colors.onErrorContainer))),
                ],
              ],
            ))),
            const SizedBox(height: 22),
            if (item.stepResults.isNotEmpty) ...[
              Text('Step results',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
                children: [
                  for (final result in item.stepResults) _StepResultRow(result: result),
                  if (item.status == WorkflowExecutionStatus.failed && item.errorStep != null)
                    _StepResultRow(
                      result: WorkflowExecutionStepResult(
                        step: item.errorStep!,
                        action: 'unknown',
                        status: 'failed',
                        message: item.errorMessage,
                      ),
                    ),
                ],
              )))),
            ],
            if (item.isFinished) ...[
              const SizedBox(height: 24),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Close'))),
              ]),
            ],
          ]),
        ))),
      );
    }));
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 120, child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).hintColor))),
      const SizedBox(width: 10),
      Expanded(child: child),
    ]),
  );
}

class _StepResultRow extends StatelessWidget {
  const _StepResultRow({required this.result});
  final WorkflowExecutionStepResult result;

  @override
  Widget build(BuildContext context) {
    final ok = result.status == 'ok';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: ok ? Colors.green.withValues(alpha: 0.15) : Theme.of(context).colorScheme.error.withValues(alpha: 0.15),
          child: Icon(ok ? Icons.check_rounded : Icons.error_rounded, size: 16, color: ok ? Colors.green : Theme.of(context).colorScheme.error),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Step ${result.step} · ${result.action}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (result.message != null) ...[
            const SizedBox(height: 3),
            Text(result.message!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ok ? null : Theme.of(context).colorScheme.error)),
          ],
          if (result.durationMs != null)
            Text('${result.durationMs}ms', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).hintColor)),
        ])),
      ]),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(child: Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.cloud_off_rounded, size: 36), const SizedBox(height: 10),
      const Text('Could not load execution', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6), Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 14),
      Wrap(spacing: 8, children: [
        OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
        TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Back')),
      ]),
    ],
  ))));
}
