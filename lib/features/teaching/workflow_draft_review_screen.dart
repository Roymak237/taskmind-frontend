import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../models/workflow_draft.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_learning_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../shared/widgets/workflow_platform_badge.dart';
import '../workflows/workflow_details_screen.dart';
import '../execution/native_workflow_run_screen.dart';
import 'widgets/inferred_step_card.dart';

class WorkflowDraftReviewScreen extends ConsumerStatefulWidget {
  const WorkflowDraftReviewScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  ConsumerState<WorkflowDraftReviewScreen> createState() =>
      _WorkflowDraftReviewScreenState();
}

class _WorkflowDraftReviewScreenState
    extends ConsumerState<WorkflowDraftReviewScreen> {
  WorkflowLearningRepository? _repository;
  WorkflowDraft? _draft;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Timer? _persistTimer;
  Future<void> _writeChain = Future<void>.value();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _applicationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    _repository ??= ref.read(workflowLearningRepositoryProvider);
    try {
      final draft = await _repository!.generate(widget.sessionId);
      if (!mounted) return;
      _nameController.text = draft.name;
      _descriptionController.text = draft.description ?? '';
      _applicationController.text = draft.applicationName;
      setState(() {
        _draft = draft;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _metadataChanged() {
    final draft = _draft;
    if (draft == null || draft.status != 'reviewing') return;
    setState(() {
      _draft = draft.copyWith(
        name: _nameController.text,
        description: _descriptionController.text,
        applicationName: _applicationController.text,
      );
    });
    _schedulePersist();
  }

  void _replaceStep(int index, InferredStep step) {
    final draft = _draft;
    if (draft == null || draft.status != 'reviewing') return;
    final steps = [...draft.steps];
    steps[index] = step;
    setState(() => _draft = draft.copyWith(steps: steps));
    _schedulePersist();
  }

  void _removeStep(int index) {
    final draft = _draft;
    if (draft == null) return;
    final steps = [...draft.steps]..removeAt(index);
    setState(() => _draft = draft.copyWith(steps: _withOrders(steps)));
    _schedulePersist();
  }

  void _moveStep(int index, int delta) {
    final draft = _draft;
    if (draft == null) return;
    final destination = index + delta;
    if (destination < 0 || destination >= draft.steps.length) return;
    final steps = [...draft.steps];
    final step = steps.removeAt(index);
    steps.insert(destination, step);
    setState(() => _draft = draft.copyWith(steps: _withOrders(steps)));
    _schedulePersist();
  }

  List<InferredStep> _withOrders(List<InferredStep> steps) => [
    for (var i = 0; i < steps.length; i++) steps[i].copyWith(order: i + 1),
  ];

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 500), () {
      _persistTimer = null;
      unawaited(_enqueuePersist());
    });
  }

  Future<void> _enqueuePersist() {
    final draft = _draft;
    final repository = _repository;
    if (draft == null || repository == null || draft.status != 'reviewing') {
      return Future<void>.value();
    }
    final snapshot = draft;
    _writeChain = _writeChain
        .then((_) async {
          await repository.update(widget.sessionId, snapshot);
        })
        .catchError((Object error) {
          if (mounted)
            setState(
              () => _error = 'Draft edits could not be saved yet: $error',
            );
        });
    return _writeChain;
  }

  Future<void> _persistCurrentDraft() async {
    _persistTimer?.cancel();
    _persistTimer = null;
    await _writeChain;
    final draft = _draft;
    final repository = _repository;
    if (draft == null || repository == null) return;
    await repository.update(widget.sessionId, draft);
  }

  void _changeAction(int index, WorkflowAction action) {
    final old = _draft!.steps[index];
    final next = InferredStep(
      stepKey: old.stepKey,
      order: old.order,
      action: action,
      target: old.target,
      targetRole: old.targetRole,
      targetLabel: old.targetLabel,
      value: action == WorkflowAction.input
          ? (old.observedValue ?? old.value ?? '')
          : null,
      observedValue: old.observedValue,
      isVariable: false,
      direction: action == WorkflowAction.scroll ? 'down' : null,
      distance: action == WorkflowAction.scroll ? 300 : null,
      url: action == WorkflowAction.navigate ? (old.url ?? old.pageUrl) : null,
      sourceEventIds: old.sourceEventIds,
      eventSequence: old.eventSequence,
      eventTimestamp: old.eventTimestamp,
      pageUrl: old.pageUrl,
      confidence: old.confidence,
      reviewReason: 'Action type changed during review.',
    );
    _replaceStep(index, next);
  }

  void _toggleVariable(int index, bool enabled) {
    final step = _draft!.steps[index];
    if (enabled) {
      final name =
          step.variableName ?? _guessVariableName(step.target) ?? 'value';
      _replaceStep(
        index,
        step.copyWith(
          isVariable: true,
          variableName: name,
          value: '{{$name}}',
          reviewReason: 'Variable chosen by user.',
        ),
      );
    } else {
      _replaceStep(
        index,
        step.copyWith(
          isVariable: false,
          clearVariableName: true,
          value: step.observedValue ?? step.value,
          reviewReason: 'Kept as a fixed value by user.',
        ),
      );
    }
  }

  String? _guessVariableName(String? label) {
    final text = (label ?? '').toLowerCase();
    if (text.contains('email')) return 'email';
    if (text.contains('phone') || text.contains('mobile'))
      return 'phone_number';
    if (text.contains('date')) return 'date';
    if (text.contains('name')) return 'customer_name';
    if (text.contains('address')) return 'address';
    return null;
  }

  Future<void> _save() async {
    final draft = _draft;
    final repository = _repository;
    if (draft == null || repository == null || draft.steps.isEmpty) return;
    final validationError = _validateDraft(draft);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _persistCurrentDraft();
      final savedWorkflow = await repository.save(widget.sessionId);
      if (!mounted) return;
      if (savedWorkflow.platform == WorkflowPlatform.android) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) =>
                NativeWorkflowRunScreen(workflowId: savedWorkflow.id),
          ),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } on WorkflowApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted)
        setState(() => _error = 'Could not save this workflow: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validateDraft(WorkflowDraft draft) {
    if (_nameController.text.trim().isEmpty) return 'Enter a workflow name.';
    if (_applicationController.text.trim().isEmpty)
      return 'Enter an application name.';
    if (draft.steps.isEmpty) return 'Add at least one workflow step.';
    for (var i = 0; i < draft.steps.length; i++) {
      final step = draft.steps[i];
      final number = i + 1;
      if (step.action != WorkflowAction.navigate &&
          (step.target == null || step.target!.trim().isEmpty)) {
        return 'Step $number needs a target.';
      }
      if (step.action == WorkflowAction.input &&
          (step.value == null || step.value!.isEmpty)) {
        return 'Step $number needs an input value.';
      }
      if (step.isVariable &&
          (step.variableName == null ||
              !RegExp(
                r'^[a-z][a-z0-9_]{0,63}$',
              ).hasMatch(step.variableName!))) {
        return 'Step $number needs a valid variable name (letters, numbers, underscores).';
      }
      if (step.action == WorkflowAction.scroll &&
          !{'up', 'down', 'left', 'right'}.contains(step.direction)) {
        return 'Step $number needs a scroll direction.';
      }
      if (step.action == WorkflowAction.navigate) {
        final uri = Uri.tryParse(step.url ?? '');
        if (uri == null ||
            !uri.hasAuthority ||
            !{'http', 'https'}.contains(uri.scheme)) {
          return 'Step $number needs a valid HTTP or HTTPS URL.';
        }
      }
    }
    return null;
  }

  Future<void> _openSavedWorkflow(WorkflowDraft draft) async {
    final id = draft.workflowId;
    if (id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkflowDetailsScreen(workflowId: id),
      ),
    );
  }

  @override
  void dispose() {
    _persistTimer?.cancel();
    if (_persistTimer != null && _draft?.status == 'reviewing') {
      unawaited(_enqueuePersist());
    }
    _nameController.dispose();
    _descriptionController.dispose();
    _applicationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(title: const Text('Review inferred workflow')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && draft == null
          ? _LoadError(
              message: _error!,
              onRetry: () => setState(() {
                _loading = true;
                _error = null;
                unawaited(_load());
              }),
            )
          : draft == null
          ? const Center(child: Text('No workflow draft is available.'))
          : _content(context, draft),
    );
  }

  Widget _content(BuildContext context, WorkflowDraft draft) {
    final report = draft.report;
    final warnings = (report['warnings'] as List<dynamic>? ?? const [])
        .cast<String>();
    final ignored = (report['ignored_events'] as List<dynamic>? ?? const []);
    final canEdit = draft.status == 'reviewing';
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 640;
          return SingleChildScrollView(
            padding: EdgeInsets.all(narrow ? 16 : 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.status == 'saved'
                          ? 'Workflow already saved'
                          : 'Review before saving',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'TaskMind uses transparent rules to turn the recorded events into a draft. Review every suggested target and variable; nothing will run automatically.',
                    ),
                    const SizedBox(height: 18),
                    _reportCard(context, report, warnings, ignored),
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Workflow information',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ),
                                WorkflowPlatformBadge(platform: draft.platform),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameController,
                              enabled: canEdit,
                              maxLength: 120,
                              decoration: const InputDecoration(
                                labelText: 'Workflow name',
                              ),
                              onChanged: (_) => _metadataChanged(),
                            ),
                            TextField(
                              controller: _descriptionController,
                              enabled: canEdit,
                              maxLength: 1000,
                              decoration: const InputDecoration(
                                labelText: 'Description',
                              ),
                              onChanged: (_) => _metadataChanged(),
                            ),
                            TextField(
                              controller: _applicationController,
                              enabled: canEdit,
                              maxLength: 160,
                              decoration: const InputDecoration(
                                labelText: 'Application name',
                              ),
                              onChanged: (_) => _metadataChanged(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Inferred steps (${draft.steps.length})',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (canEdit)
                          TextButton.icon(
                            onPressed: draft.steps.length >= 100
                                ? null
                                : _appendStep,
                            icon: const Icon(Icons.add),
                            label: const Text('Add step'),
                          ),
                      ],
                    ),
                    if (draft.steps.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text(
                            'No usable steps were inferred. Review the session events or add a step manually.',
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < draft.steps.length; i++)
                        InferredStepCard(
                          step: draft.steps[i],
                          index: i,
                          count: draft.steps.length,
                          canEdit: canEdit,
                          supportsPostconditions:
                              draft.platform == WorkflowPlatform.browser,
                          onActionChanged: (action) => _changeAction(i, action),
                          onTargetChanged: (value) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(
                              target: value,
                              targetLabel: value,
                            ),
                          ),
                          onInputChanged: (value) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(value: value),
                          ),
                          onVariableChanged: (enabled) =>
                              _toggleVariable(i, enabled),
                          onVariableNameChanged: (value) {
                            var normalized = value
                                .trim()
                                .toLowerCase()
                                .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
                                .replaceAll(RegExp(r'^_+'), '');
                            if (normalized.isEmpty ||
                                !RegExp(r'^[a-z]').hasMatch(normalized))
                              normalized = 'value_$normalized';
                            normalized = normalized.length > 64
                                ? normalized.substring(0, 64)
                                : normalized;
                            _replaceStep(
                              i,
                              draft.steps[i].copyWith(
                                variableName: normalized,
                                value: '{{$normalized}}',
                              ),
                            );
                          },
                          onDirectionChanged: (direction) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(direction: direction),
                          ),
                          onDistanceChanged: (distance) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(distance: distance),
                          ),
                          onUrlChanged: (url) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(url: url),
                          ),
                          onExpectedResultChanged: (expected) => _replaceStep(
                            i,
                            draft.steps[i].copyWith(
                              expectedResult: expected,
                              clearExpectedResult: expected == null,
                            ),
                          ),
                          onMove: (delta) => _moveStep(i, delta),
                          onRemove: () => _removeStep(i),
                        ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (draft.status == 'saved')
                      FilledButton.icon(
                        onPressed: () => _openSavedWorkflow(draft),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Open saved workflow'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _saving || draft.steps.isEmpty
                            ? null
                            : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(
                          _saving ? 'Saving…' : 'Save reviewed workflow',
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _reportCard(
    BuildContext context,
    Map<String, dynamic> report,
    List<String> warnings,
    List<dynamic> ignored,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.secondaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Inference report',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ReportChip(
                  label: 'Events',
                  value: '${report['source_event_count'] ?? 0}',
                ),
                _ReportChip(
                  label: 'Steps',
                  value: '${report['inferred_step_count'] ?? 0}',
                ),
                _ReportChip(
                  label: 'Excluded',
                  value: '${report['ignored_event_count'] ?? 0}',
                ),
                _ReportChip(
                  label: 'Pages',
                  value: '${report['page_context_count'] ?? 0}',
                ),
              ],
            ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final warning in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(warning)),
                    ],
                  ),
                ),
            ],
            if (ignored.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Excluded event details'),
                children: [
                  for (final item in ignored)
                    ListTile(
                      dense: true,
                      title: Text('Event ${item['sequence'] ?? '?'}'),
                      subtitle: Text('${item['reason'] ?? 'Excluded'}'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  void _appendStep() {
    final draft = _draft;
    if (draft == null || draft.steps.length >= 100) return;
    final step = InferredStep(
      stepKey: DateTime.now().microsecondsSinceEpoch.toString(),
      order: draft.steps.length + 1,
      action: WorkflowAction.click,
      target: '',
      isVariable: false,
      confidence: 1,
      sourceEventIds: const [],
      reviewReason: 'Added manually during review.',
    );
    setState(() => _draft = draft.copyWith(steps: [...draft.steps, step]));
    _schedulePersist();
  }
}

class _ReportChip extends StatelessWidget {
  const _ReportChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Chip(label: Text('$label: $value'));
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}
