import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_execution_repository.dart';
import '../../shared/widgets/workflow_platform_badge.dart';
import 'workflow_execution_progress_screen.dart';
import 'native_workflow_run_screen.dart';

class WorkflowExecutionScreen extends ConsumerStatefulWidget {
  const WorkflowExecutionScreen({super.key, this.workflowId});

  final int? workflowId;

  @override
  ConsumerState<WorkflowExecutionScreen> createState() =>
      _WorkflowExecutionScreenState();
}

class _WorkflowExecutionScreenState
    extends ConsumerState<WorkflowExecutionScreen> {
  Timer? _searchTimer;
  final _searchController = TextEditingController();
  String _search = '';
  bool _running = false;
  String? _error;
  Workflow? _selected;
  final Map<String, TextEditingController> _variableControllers = {};

  @override
  void initState() {
    super.initState();
    final workflowId = widget.workflowId;
    if (workflowId != null) {
      Future.microtask(() async {
        try {
          final workflow = await ref.read(
            workflowDetailProvider(workflowId).future,
          );
          if (mounted) _selectWorkflow(workflow);
        } catch (error) {
          if (mounted)
            setState(() => _error = 'Could not load this workflow: $error');
        }
      });
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    for (final controller in _variableControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  Set<String> _variableNames(Workflow workflow) {
    final names = <String>{};
    final placeholder = RegExp(r'\{\{([a-z][a-z0-9_]*)\}\}');
    for (final step in workflow.steps) {
      if (step.variableName?.isNotEmpty == true) names.add(step.variableName!);
      for (final match in placeholder.allMatches(step.value ?? '')) {
        names.add(match.group(1)!);
      }
      for (final match in placeholder.allMatches(step.url ?? '')) {
        names.add(match.group(1)!);
      }
    }
    return names;
  }

  void _selectWorkflow(Workflow workflow) {
    setState(() {
      _selected = workflow;
      _error = null;
      for (final controller in _variableControllers.values) {
        controller.dispose();
      }
      _variableControllers.clear();
      for (final name in _variableNames(workflow)) {
        _variableControllers[name] = TextEditingController();
      }
    });
  }

  Future<void> _startExecution() async {
    if (_selected == null) return;
    final variables = <String, String>{};
    for (final entry in _variableControllers.entries) {
      variables[entry.key] = entry.value.text.trim();
    }

    final missing = _variableControllers.entries
        .where((entry) => entry.value.text.trim().isEmpty)
        .map((entry) => entry.key)
        .toList();
    if (missing.isNotEmpty) {
      setState(
        () => _error = 'Please provide values for: ${missing.join(', ')}',
      );
      return;
    }

    if (_selected!.platform == WorkflowPlatform.android) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NativeWorkflowRunScreen(
            workflowId: _selected!.id,
            initialValues: variables,
          ),
        ),
      );
      return;
    }

    final workflowToRun = _selected!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm workflow run'),
        content: Text(
          'TaskMind will open ${workflowToRun.applicationName}, perform ${workflowToRun.steps.length} reviewed steps, and check any configured postconditions. Continue only if the workflow and values are correct.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm and run'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final execution = await ref
          .read(workflowExecutionRepositoryProvider)
          .execute(_selected!.id, variables);
      if (mounted) {
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) =>
                WorkflowExecutionProgressScreen(executionId: execution.id),
          ),
        );
      }
    } on WorkflowExecutionApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not start execution. Is the backend running?',
        );
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Execute workflows')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = constraints.maxWidth < 600 ? 16.0 : 28.0;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(padding, 16, padding, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Execute workflows',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Run saved workflows. Supply values for any variables, '
                        'then TaskMind will replay the steps.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.hintColor,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _searchController,
                        onChanged: _searchChanged,
                        decoration: InputDecoration(
                          hintText: 'Search workflows',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    _searchChanged('');
                                  },
                                ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          filled: true,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _WorkflowsList(
                        search: _search,
                        selected: _selected,
                        onTap: _selectWorkflow,
                      ),
                      if (_selected != null) ...[
                        const SizedBox(height: 28),
                        _VariableInputPanel(controllers: _variableControllers),
                        const SizedBox(height: 24),
                        if (_error != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _running
                                  ? null
                                  : () => setState(() => _selected = null),
                              child: const Text('Choose another'),
                            ),
                            const SizedBox(width: 10),
                            FilledButton.icon(
                              onPressed: _running ? null : _startExecution,
                              icon: _running
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.play_circle_rounded),
                              label: Text(
                                _running ? 'Starting…' : 'Run workflow',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WorkflowsList extends ConsumerWidget {
  const _WorkflowsList({
    required this.search,
    required this.selected,
    required this.onTap,
  });
  final String search;
  final Workflow? selected;
  final void Function(Workflow) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workflows = ref.watch(
      workflowListProvider(WorkflowFilter(search: search)),
    );

    return workflows.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 36),
              const SizedBox(height: 10),
              const Text(
                'Could not load workflows',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(error.toString(), textAlign: TextAlign.center),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => ref.invalidate(
                  workflowListProvider(WorkflowFilter(search: search)),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_circle_outline_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No workflows yet',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create a workflow first in the Teach section, then run it here.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.school_rounded),
                    label: const Text('Go to Teach'),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'All workflows',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${items.length} ${items.length == 1 ? 'workflow' : 'workflows'}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...items.map(
              (workflow) => _WorkflowExecutionCard(
                workflow: workflow,
                selected: selected?.id == workflow.id,
                onTap: () => onTap(workflow),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WorkflowExecutionCard extends StatelessWidget {
  const _WorkflowExecutionCard({
    required this.workflow,
    required this.selected,
    required this.onTap,
  });
  final Workflow workflow;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final variableCount = workflow.steps
        .where(
          (step) => step.variableName != null && step.variableName!.isNotEmpty,
        )
        .length;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      workflow.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle, color: Colors.green),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                workflow.applicationName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WorkflowPlatformBadge(platform: workflow.platform),
                  Text(
                    '${workflow.steps.length} step${workflow.steps.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  if (variableCount > 0) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.label,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    Text(
                      '$variableCount variable${variableCount == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VariableInputPanel extends StatelessWidget {
  const _VariableInputPanel({required this.controllers});
  final Map<String, TextEditingController> controllers;

  @override
  Widget build(BuildContext context) {
    if (controllers.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Workflow variables',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Supply values for the variables used in this workflow.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 18),
            ...controllers.entries.map((entry) {
              final name = entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '{{$name}}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: entry.value,
                      decoration: InputDecoration(
                        labelText: 'Value for $name',
                        hintText: 'Enter text to substitute for {{$name}}',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
