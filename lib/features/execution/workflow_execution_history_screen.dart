import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow_execution.dart';
import '../../providers/workflow_providers.dart';
import '../../shared/widgets/date_label.dart';
import 'workflow_execution_progress_screen.dart';

class WorkflowExecutionHistoryScreen extends ConsumerStatefulWidget {
  const WorkflowExecutionHistoryScreen({super.key});

  @override
  ConsumerState<WorkflowExecutionHistoryScreen> createState() => _WorkflowExecutionHistoryScreenState();
}

class _WorkflowExecutionHistoryScreenState extends ConsumerState<WorkflowExecutionHistoryScreen> {
  Timer? _searchTimer;
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final executions = ref.watch(executionListProvider);

    return SafeArea(child: LayoutBuilder(builder: (context, constraints) {
      final padding = constraints.maxWidth < 600 ? 16.0 : 28.0;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Execution history',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Past workflow runs and their outcomes.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).hintColor)),
            ])),
          ]),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: EdgeInsets.fromLTRB(padding, 0, padding, 16),
          child: TextField(
            controller: _searchController,
            onChanged: _searchChanged,
            decoration: InputDecoration(
              hintText: 'Search executions',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                tooltip: 'Clear search', icon: const Icon(Icons.close_rounded),
                onPressed: () { _searchController.clear(); _searchChanged(''); },
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              filled: true,
            ),
          ),
        ),
        Expanded(
          child: executions.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _LoadError(message: error.toString(), onRetry: () => ref.invalidate(executionListProvider)),
            data: (items) {
              final filtered = items.where((e) =>
                  e.workflowName.toLowerCase().contains(_search.toLowerCase())).toList();
              if (filtered.isEmpty) {
                return const _EmptyState();
              }
              return ListView.builder(
                padding: EdgeInsets.fromLTRB(padding, 0, padding, 32),
                itemCount: filtered.length,
                itemBuilder: (context, index) => _ExecutionCard(execution: filtered[index]),
              );
            },
          ),
        ),
      ]);
    }));
  }
IconData _executionStatusIcon(WorkflowExecutionStatus status) {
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

Color _executionStatusColor(BuildContext context, WorkflowExecutionStatus status) {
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

class _ExecutionCard extends StatelessWidget {
  const _ExecutionCard({required this.execution});
  final WorkflowExecutionSummary execution;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WorkflowExecutionProgressScreen(executionId: execution.id),
        )),
        child: Padding(padding: const EdgeInsets.all(18), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Execution ${execution.id}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(execution.workflowName, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
              ])),
              Icon(_executionStatusIcon(execution.status), color: _executionStatusColor(context, execution.status)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _executionStatusColor(context, execution.status).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(execution.status.label,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _executionStatusColor(context, execution.status))),
              ),
              const Spacer(),
              Text('${dateLabel(execution.startedAt)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).hintColor)),
              if (execution.completedAt != null) ...[
                const SizedBox(width: 12),
                Text(dateLabel(execution.completedAt!),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).hintColor)),
              ],
            ]),
          ],
        )),
      ),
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
      const Text('Could not load executions', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6), Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 14), OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
    ],
  ))));
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 42), child: Column(
    children: [
      Icon(Icons.history_rounded, size: 48, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 12),
      Text('No executions yet', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text('Run a workflow to see its execution history here.'),
    ],
  )));
}
