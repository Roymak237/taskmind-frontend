import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../execution/native_workflow_run_screen.dart';
import '../execution/workflow_execution_screen.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_repository.dart';
import '../../shared/widgets/date_label.dart';
import '../../shared/widgets/workflow_platform_badge.dart';
import '../../shared/widgets/workflow_step_tile.dart';
import 'workflow_form_screen.dart';

class WorkflowDetailsScreen extends ConsumerStatefulWidget {
  const WorkflowDetailsScreen({super.key, required this.workflowId});
  final int workflowId;

  @override
  ConsumerState<WorkflowDetailsScreen> createState() =>
      _WorkflowDetailsScreenState();
}

class _WorkflowDetailsScreenState extends ConsumerState<WorkflowDetailsScreen> {
  bool _deleting = false;

  Future<void> _exportWorkflow() async {
    try {
      final document = await ref
          .read(workflowRepositoryProvider)
          .exportWorkflow(widget.workflowId);
      await Clipboard.setData(
        ClipboardData(
          text: const JsonEncoder.withIndent('  ').convert(document),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Versioned workflow JSON copied to clipboard.'),
          ),
        );
      }
    } on WorkflowApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _edit(Workflow workflow) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => WorkflowFormScreen(workflow: workflow)),
    );
    if (saved == true) {
      ref.invalidate(workflowDetailProvider(widget.workflowId));
      ref.invalidate(workflowListProvider(const WorkflowFilter()));
    }
  }

  Future<void> _delete(Workflow workflow) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded),
        title: const Text('Delete workflow?'),
        content: Text('“${workflow.name}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(workflowRepositoryProvider).delete(workflow.id);
      ref.invalidate(workflowDetailProvider(widget.workflowId));
      if (mounted) Navigator.of(context).pop(true);
    } on WorkflowApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The workflow could not be deleted.')),
        );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workflow = ref.watch(workflowDetailProvider(widget.workflowId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workflow details'),
        actions: [
          IconButton(
            tooltip: 'Export workflow JSON',
            onPressed: _exportWorkflow,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: workflow.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _DetailsError(
          message: error.toString(),
          onRetry: () =>
              ref.invalidate(workflowDetailProvider(widget.workflowId)),
        ),
        data: (item) => _details(context, item),
      ),
    );
  }

  Widget _details(BuildContext context, Workflow workflow) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth < 600 ? 18.0 : 30.0;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padding, 14, padding, 30),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                workflow.name,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                workflow.description?.isNotEmpty == true
                                    ? workflow.description!
                                    : 'No description provided.',
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: Theme.of(context).hintColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (constraints.maxWidth >= 520) ...[
                          const SizedBox(width: 14),
                          OutlinedButton.icon(
                            onPressed: _deleting ? null : () => _edit(workflow),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit'),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: _deleting
                                ? null
                                : () => _delete(workflow),
                            tooltip: 'Delete workflow',
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ],
                    ),
                    if (constraints.maxWidth < 520) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _deleting
                                  ? null
                                  : () => _edit(workflow),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filledTonal(
                            onPressed: _deleting
                                ? null
                                : () => _delete(workflow),
                            tooltip: 'Delete workflow',
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Wrap(
                          spacing: 22,
                          runSpacing: 18,
                          children: [
                            _Info(
                              label: 'Platform',
                              child: WorkflowPlatformBadge(
                                platform: workflow.platform,
                              ),
                            ),
                            _Info(
                              label: 'Application',
                              child: Text(
                                workflow.applicationName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            _Info(
                              label: 'Status',
                              child: Text(
                                workflow.status[0].toUpperCase() +
                                    workflow.status.substring(1),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            _Info(
                              label: 'Created',
                              child: Text(dateLabel(workflow.createdAt)),
                            ),
                            _Info(
                              label: 'Last updated',
                              child: Text(dateLabel(workflow.updatedAt)),
                            ),
                            if (workflow.lastExecutedAt != null)
                              _Info(
                                label: 'Last executed',
                                child: Text(
                                  dateLabel(workflow.lastExecutedAt!),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Workflow steps',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${workflow.steps.length} ${workflow.steps.length == 1 ? 'step' : 'steps'}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            for (final step in workflow.steps)
                              WorkflowStepTile(step: step),
                            if (workflow.steps.isEmpty)
                              const Text('This workflow has no steps.'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: workflow.status == 'archived'
                          ? null
                          : () async {
                              if (workflow.platform ==
                                  WorkflowPlatform.android) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => NativeWorkflowRunScreen(
                                      workflowId: workflow.id,
                                    ),
                                  ),
                                );
                              } else {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => WorkflowExecutionScreen(
                                      workflowId: workflow.id,
                                    ),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Run workflow'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Review each run before confirming. Android runs on this phone; browser runs use the backend host.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 180,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

class _DetailsError extends StatelessWidget {
  const _DetailsError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 38),
          const SizedBox(height: 10),
          const Text(
            'Could not load this workflow',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Back'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
