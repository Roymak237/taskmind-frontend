import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_repository.dart';

class WorkflowFormScreen extends ConsumerStatefulWidget {
  const WorkflowFormScreen({super.key, this.workflow});
  final Workflow? workflow;

  @override
  ConsumerState<WorkflowFormScreen> createState() => _WorkflowFormScreenState();
}

class _WorkflowFormScreenState extends ConsumerState<WorkflowFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _application = TextEditingController();
  final _steps = <_StepDraft>[];
  WorkflowPlatform _platform = WorkflowPlatform.browser;
  String _status = 'active';
  bool _saving = false;
  String? _error;

  bool get _editing => widget.workflow != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.workflow;
    if (existing != null) {
      _name.text = existing.name;
      _description.text = existing.description ?? '';
      _application.text = existing.applicationName;
      _platform = existing.platform;
      _status = existing.status;
      _steps.addAll(existing.steps.map(_StepDraft.fromStep));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _application.dispose();
    for (final step in _steps) {
      step.dispose();
    }
    super.dispose();
  }

  void _addStep() {
    if (_steps.length >= 100) return;
    setState(() => _steps.add(_StepDraft()));
  }

  void _removeStep(int index) {
    final removed = _steps.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final step = _steps.removeAt(oldIndex);
      _steps.insert(newIndex, step);
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    if (_steps.isEmpty) {
      setState(() => _error = 'Add at least one step to this workflow.');
      return;
    }

    final payload = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      'platform': _platform.value,
      'application_name': _application.text.trim(),
      'status': _status,
      'steps': [
        for (var i = 0; i < _steps.length; i++)
          _steps[i].toJson(
            i + 1,
            includeExpectedResult: _platform == WorkflowPlatform.browser,
          ),
      ],
    };

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(workflowRepositoryProvider);
      if (_editing) {
        await repository.update(widget.workflow!.id, payload);
        ref.invalidate(workflowDetailProvider(widget.workflow!.id));
      } else {
        await repository.create(payload);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on WorkflowApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'The workflow could not be saved. Please try again.',
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_editing ? 'Edit workflow' : 'Create workflow')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth < 600 ? 16.0 : 28.0;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _editing
                            ? 'Update the details and ordered steps.'
                            : 'Describe a workflow and add its steps manually.',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 22),
                      TextFormField(
                        controller: _name,
                        maxLength: 120,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Workflow name',
                          hintText: 'e.g. Register Customer',
                          prefixIcon: Icon(Icons.account_tree_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter a workflow name'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _description,
                        maxLength: 1000,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                          hintText: 'What does this workflow describe?',
                        ),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, rowConstraints) {
                          final stacked = rowConstraints.maxWidth < 560;
                          final platform =
                              DropdownButtonFormField<WorkflowPlatform>(
                                initialValue: _platform,
                                decoration: const InputDecoration(
                                  labelText: 'Platform',
                                  prefixIcon: Icon(Icons.devices_rounded),
                                ),
                                items: WorkflowPlatform.values
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(value.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) => setState(
                                  () => _platform = value ?? _platform,
                                ),
                              );
                          final app = TextFormField(
                            controller: _application,
                            maxLength: 160,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Application name',
                              prefixIcon: const Icon(Icons.apps_rounded),
                              hintText: _platform == WorkflowPlatform.android
                                  ? 'App name (e.g., Calculator, Settings) or package'
                                  : _platform == WorkflowPlatform.windows
                                  ? 'Executable name (e.g., notepad.exe, calc.exe) or full path'
                                  : 'Website or web app name',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Enter the application name'
                                : null,
                          );
                          if (stacked)
                            return Column(
                              children: [
                                platform,
                                const SizedBox(height: 12),
                                app,
                              ],
                            );
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: platform),
                              const SizedBox(width: 14),
                              Expanded(child: app),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          prefixIcon: Icon(Icons.flag_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'active',
                            child: Text('Active'),
                          ),
                          DropdownMenuItem(
                            value: 'paused',
                            child: Text('Paused'),
                          ),
                          DropdownMenuItem(
                            value: 'archived',
                            child: Text('Archived'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _status = value ?? _status),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Steps',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Reorder steps and add an expected result when TaskMind can check the outcome.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context).hintColor,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _steps.length < 100 ? _addStep : null,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add step'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_steps.isEmpty)
                        _NoSteps(onAdd: _addStep)
                      else
                        ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          itemCount: _steps.length,
                          onReorder: _reorder,
                          itemBuilder: (context, index) => _StepEditor(
                            key: _steps[index].key,
                            draft: _steps[index],
                            order: index + 1,
                            supportsPostconditions:
                                _platform == WorkflowPlatform.browser,
                            onRemove: () => _removeStep(index),
                            dragHandle: ReorderableDragStartListener(
                              index: index,
                              child: const Icon(Icons.drag_indicator_rounded),
                            ),
                          ),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () => Navigator.of(context).maybePop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_rounded),
                            label: Text(
                              _saving
                                  ? 'Saving…'
                                  : _editing
                                  ? 'Save changes'
                                  : 'Save workflow',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _StepDraft {
  _StepDraft({
    this.action = WorkflowAction.click,
    this.direction = 'down',
    this.expectedResult,
  }) : key = UniqueKey();
  factory _StepDraft.fromStep(WorkflowStep step) {
    final draft = _StepDraft(
      action: step.action,
      direction: step.direction ?? 'down',
      expectedResult: step.expectedResult == null
          ? null
          : Map<String, dynamic>.from(step.expectedResult!),
    );
    draft.target.text = step.target ?? '';
    draft.targetRole = step.targetRole;
    draft.value.text = step.value ?? '';
    draft.variableName.text = step.variableName ?? '';
    draft.url.text = step.url ?? '';
    draft.distance.text = step.distance?.toString() ?? '300';
    return draft;
  }

  final Key key;
  WorkflowAction action;
  String direction;
  String? targetRole;
  Map<String, dynamic>? expectedResult;
  final target = TextEditingController();
  final value = TextEditingController();
  final variableName = TextEditingController();
  final url = TextEditingController();
  final distance = TextEditingController(text: '300');

  Map<String, dynamic> toJson(
    int order, {
    bool includeExpectedResult = true,
  }) => {
    'order': order,
    'action': action.value,
    if (action == WorkflowAction.click ||
        action == WorkflowAction.input ||
        (action == WorkflowAction.scroll && target.text.trim().isNotEmpty))
      'target': target.text.trim(),
    if ((action == WorkflowAction.click || action == WorkflowAction.input) &&
        target.text.trim().isNotEmpty)
      'target_label': target.text.trim(),
    if (targetRole != null && targetRole!.isNotEmpty) 'target_role': targetRole,
    if (action == WorkflowAction.input) ...{
      'value': value.text,
      if (variableName.text.trim().isNotEmpty)
        'variable_name': variableName.text.trim()
      else if (RegExp(
            r'^\{\{([a-z][a-z0-9_]*)\}\}$',
          ).firstMatch(value.text.trim()) !=
          null)
        'variable_name': RegExp(
          r'^\{\{([a-z][a-z0-9_]*)\}\}$',
        ).firstMatch(value.text.trim())!.group(1),
    },
    if (action == WorkflowAction.scroll) ...{
      'direction': direction,
      if (distance.text.trim().isNotEmpty)
        'distance': int.parse(distance.text.trim()),
    },
    if (action == WorkflowAction.navigate) 'url': url.text.trim(),
    if (includeExpectedResult && expectedResult != null)
      'expected_result': expectedResult,
  };

  void dispose() {
    target.dispose();
    value.dispose();
    variableName.dispose();
    url.dispose();
    distance.dispose();
  }
}

class _StepEditor extends StatefulWidget {
  const _StepEditor({
    super.key,
    required this.draft,
    required this.order,
    required this.supportsPostconditions,
    required this.onRemove,
    required this.dragHandle,
  });
  final _StepDraft draft;
  final int order;
  final bool supportsPostconditions;
  final VoidCallback onRemove;
  final Widget dragHandle;

  @override
  State<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends State<_StepEditor> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Step ${widget.order}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                widget.dragHandle,
                IconButton(
                  tooltip: 'Remove step',
                  onPressed: widget.onRemove,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<WorkflowAction>(
              initialValue: draft.action,
              decoration: const InputDecoration(
                labelText: 'Action',
                prefixIcon: Icon(Icons.touch_app_rounded),
              ),
              items: WorkflowAction.values
                  .map(
                    (action) => DropdownMenuItem(
                      value: action,
                      child: Text(action.label),
                    ),
                  )
                  .toList(),
              onChanged: (action) {
                if (action != null) setState(() => draft.action = action);
              },
            ),
            const SizedBox(height: 12),
            if (draft.action == WorkflowAction.click ||
                draft.action == WorkflowAction.input)
              TextFormField(
                controller: draft.target,
                decoration: const InputDecoration(
                  labelText: 'Target',
                  hintText: 'Button or field label',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a target'
                    : null,
              ),
            if (draft.action == WorkflowAction.input) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: draft.value,
                decoration: const InputDecoration(
                  labelText: 'Text value',
                  hintText: 'Text or {{variable_name}}',
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter text or a variable placeholder'
                    : null,
              ),
              if (draft.variableName.text.isNotEmpty) ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: draft.variableName,
                  decoration: const InputDecoration(labelText: 'Variable name'),
                ),
              ],
            ],
            if (draft.action == WorkflowAction.scroll) ...[
              TextFormField(
                controller: draft.target,
                decoration: const InputDecoration(
                  labelText: 'Target (optional)',
                  hintText: 'Page or scroll area',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: draft.direction,
                      decoration: const InputDecoration(labelText: 'Direction'),
                      items: const [
                        DropdownMenuItem(value: 'down', child: Text('Down')),
                        DropdownMenuItem(value: 'up', child: Text('Up')),
                        DropdownMenuItem(value: 'left', child: Text('Left')),
                        DropdownMenuItem(value: 'right', child: Text('Right')),
                      ],
                      onChanged: (value) =>
                          setState(() => draft.direction = value ?? 'down'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: draft.distance,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Distance (px)',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final number = int.tryParse(value);
                        return number == null || number < 1 || number > 10000
                            ? 'Use 1–10000'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
            ],
            if (draft.action == WorkflowAction.navigate)
              TextFormField(
                controller: draft.url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Destination URL',
                  hintText: 'https://example.com',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a destination'
                    : null,
              ),
            if (widget.supportsPostconditions) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: (draft.expectedResult?['type'] as String?) ?? '',
                decoration: const InputDecoration(
                  labelText: 'Check after this step',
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
                onChanged: (type) => setState(() {
                  draft.expectedResult = type == null || type.isEmpty
                      ? null
                      : {
                          'type': type,
                          if (draft.expectedResult?['target'] != null)
                            'target': draft.expectedResult!['target'],
                        };
                }),
              ),
              if (draft.expectedResult?['type'] != null &&
                  draft.expectedResult?['type'] != 'value_present')
                TextFormField(
                  key: ValueKey('${draft.key}-expected-target'),
                  initialValue:
                      draft.expectedResult?['target']?.toString() ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Expected text or URL fragment',
                  ),
                  onChanged: (value) => draft.expectedResult = {
                    ...?draft.expectedResult,
                    'target': value,
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoSteps extends StatelessWidget {
  const _NoSteps({required this.onAdd});
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Icon(
            Icons.playlist_add_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Add at least one action to make this workflow runnable.',
            ),
          ),
          TextButton(onPressed: onAdd, child: const Text('Add step')),
        ],
      ),
    ),
  );
}
