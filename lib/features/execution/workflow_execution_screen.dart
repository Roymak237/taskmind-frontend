import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_execution_repository.dart';
import '../../shared/widgets/workflow_platform_badge.dart';
import 'workflow_execution_progress_screen.dart';

class WorkflowExecutionScreen extends ConsumerStatefulWidget {
  const WorkflowExecutionScreen({super.key});

  @override
  ConsumerState<WorkflowExecutionScreen> createState() => _WorkflowExecutionScreenState();
}

class _WorkflowExecutionScreenState extends ConsumerState<WorkflowExecutionScreen> {
  Timer? _searchTimer;
  final _searchController = TextEditingController();
  String _search = '';
  bool _running = false;
  String? _error;
  Workflow? _selected;
  final Map<String, TextEditingController> _variableControllers = {};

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
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  List<WorkflowStep> _variableSteps(Workflow workflow) {
    return workflow.steps.where((step) {
      final hasVariable = step.variableName != null && step.variableName!.isNotEmpty;
      final unresolved = step.value != null &&
          RegExp(r'\{\{[a-z][a-z0-9_]*\}\}').hasMatch(step.value!);
      return hasVariable || unresolved;
    }).toList();
  }

  void _selectWorkflow(Workflow workflow) {
    setState(() {
      _selected = workflow;
      _error = null;
      _variableControllers.clear();
      for (final step in _variableSteps(workflow)) {
        final name = step.variableName ?? '';
        final defaultValue = step.value != null
            ? step.value!.replaceAllMapped(
                RegExp(r'\{\{([a-z][a-z0-9_]*)\}\}'), (match) => match.group(1) ?? '')
            : '';
        _variableControllers[name] = TextEditingController(text: defaultValue);
      }
    });
  }

  Future<void> _startExecution() async {
    if (_selected == null) return;
    final variables = <String, String>{};
    for (final entry in _variableControllers.entries) {
      variables[entry.key] = entry.value.text.trim();
    }

    final missing = <String>[];
    for (final step in _variableSteps(_selected!)) {
      final name = step.variableName;
      if (name != null && name.isNotEmpty && (variables[name] ?? '').isEmpty) {
        missing.add(name);
      }
    }
    if (missing.isNotEmpty) {
      setState(() => _error = 'Please provide values for: ${missing.join(', ')}');
      return;
    }

    setState(() { _running = true; _error = null; });
    try {
      final execution = await ref.read(workflowExecutionRepositoryProvider).execute(
        _selected!.id,
        variables,
      );
      if (mounted) {
        await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => WorkflowExecutionProgressScreen(executionId: execution.id),
        ));
      }
    } on WorkflowExecutionApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not start execution. Try again.');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workflows = ref.watch(workflowListProvider(WorkflowFilter(
      search: _search,
      platform: WorkflowPlatform.browser,
    )));

    return SafeArea(child: LayoutBuilder(builder: (context, constraints) {
      final padding = constraints.maxWidth < 600 ? 16.0 : 28.0;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(padding, 16, padding, 32),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Execute workflows',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Run saved browser workflows. Supply values for any variables, then TaskMind will replay the steps in a browser.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).hintColor)),
            const SizedBox(height: 24),
            TextField(
              controller: _searchController,
              onChanged: _searchChanged,
              decoration: InputDecoration(
                hintText: 'Search workflows',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                  tooltip: 'Clear search', icon: const Icon(Icons.close_rounded),
                  onPressed: () { _searchController.clear(); _searchChanged(''); },
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                filled: true,
              ),
            ),
            const SizedBox(height: 22),
            workflows.when(
              loading: () => const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
              error: (error, _) => _LoadError(message: error.toString(), onRetry: () => ref.invalidate(workflowListProvider(WorkflowFilter(search: _search, platform: WorkflowPlatform.browser)))),
              data: (items) {
                if (items.isEmpty) {
                  return const _EmptyState();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text('Browser workflows',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                      Text('${items.length} ${items.length == 1 ? 'workflow' : 'workflows'}',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
                    ]),
                    const SizedBox(height: 14),
                    ...items.map((workflow) => _WorkflowExecutionCard(
                      workflow: workflow,
                      selected: _selected?.id == workflow.id,
                      onTap: () => _selectWorkflow(workflow),
                    )),
                    if (_selected != null) ...[
                      const SizedBox(height: 28),
                      _VariableInputPanel(workflow: _selected!),
                      const SizedBox(height: 24),
                      if (_error != null) ...[
                        Container(width: double.infinity, padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: Theme.of(context).colorScheme.errorContainer, borderRadius: BorderRadius.circular(14)),
                          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer))),
                        const SizedBox(height: 16),
                      ],
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        TextButton(onPressed: _running ? null : () => setState(() => _selected = null), child: const Text('Choose another')),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: _running ? null : _startExecution,
                          icon: _running ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_circle_rounded),
                          label: Text(_running ? 'Starting…' : 'Run workflow'),
                        ),
                      ]),
                    ],
                  ],
                );
              },
            ),
          ]),
        ))),
      );
    }));
  }
}

class _WorkflowExecutionCard extends StatelessWidget {
  const _WorkflowExecutionCard({required this.workflow, required this.selected, required this.onTap});
  final Workflow workflow;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final variableCount = workflow.steps.where((step) => step.variableName != null && step.variableName!.isNotEmpty).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(18), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(workflow.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            if (selected) const Icon(Icons.check_circle, color: Colors.green),
          ]),
          const SizedBox(height: 7),
          Text(workflow.applicationName, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
          const Spacer(),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            WorkflowPlatformBadge(platform: workflow.platform),
            Text('${workflow.steps.length} step${workflow.steps.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.labelMedium),
            if (variableCount > 0) ...[
              const SizedBox(width: 8),
              Icon(Icons.label, size: 16, color: Theme.of(context).colorScheme.primary),
              Text('$variableCount variable${variableCount == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.labelMedium),
            ],
          ]),
        ],
      )))),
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
      const Text('Could not load workflows', style: TextStyle(fontWeight: FontWeight.w700)),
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
      Icon(Icons.play_circle_outline_rounded, size: 48, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 12),
      Text('No browser workflows', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text('Create a browser workflow first, then run it here.'),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.add_rounded), label: const Text('Create workflow')),
    ],
  )));
}

class _VariableInputPanel extends StatelessWidget {
  const _VariableInputPanel({required this.workflow});
  final Workflow workflow;

  @override
  Widget build(BuildContext context) {
    final variableSteps = workflow.steps.where((step) =>
        step.variableName != null && step.variableName!.isNotEmpty).toList();
    if (variableSteps.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(padding: const EdgeInsets.all(18), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Workflow variables',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Supply values for the variables used in this workflow.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
          const SizedBox(height: 18),
          ...variableSteps.map((step) {
            final name = step.variableName ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Step ${step.order} · ${step.action.label}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700))),
                  Text('{{$name}}', style: const TextStyle(fontFamily: 'monospace', color: Colors.blue)),
                ]),
                const SizedBox(height: 6),
                Text(step.target ?? 'No target', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor)),
                const SizedBox(height: 10),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: 'Value for $name',
                    hintText: 'Enter text to substitute for {{$name}}',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                  ),
                ),
              ]),
            );
          }),
        ],
      )),
    );
  }
}
