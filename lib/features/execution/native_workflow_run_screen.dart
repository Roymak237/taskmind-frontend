import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';

class NativeWorkflowRunScreen extends ConsumerStatefulWidget {
  const NativeWorkflowRunScreen({
    super.key,
    required this.workflowId,
    this.initialValues = const {},
  });
  final int workflowId;
  final Map<String, String> initialValues;

  @override
  ConsumerState<NativeWorkflowRunScreen> createState() =>
      _NativeWorkflowRunScreenState();
}

class _NativeWorkflowRunScreenState
    extends ConsumerState<NativeWorkflowRunScreen> {
  static const _control = MethodChannel('taskmind/native_teaching');
  late final Future<Workflow> _workflowFuture;
  final Map<String, TextEditingController> _variables = {};
  final List<String> _log = [];
  bool _running = false;
  bool _initialized = false;
  bool _reportedFailure = false;
  bool _stopRequested = false;
  String? _error;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _workflowFuture = ref.read(
      workflowDetailProvider(widget.workflowId).future,
    );
  }

  void _initVariables(Workflow workflow) {
    if (_initialized) return;
    _initialized = true;
    for (final item in workflow.steps) {
      final name = item.variableName;
      if (name != null && name.isNotEmpty) {
        _variables.putIfAbsent(
          name,
          () => TextEditingController(text: widget.initialValues[name] ?? ''),
        );
      }
      for (final match in RegExp(
        r'\{\{([a-z][a-z0-9_]*)\}\}',
      ).allMatches(item.value ?? '')) {
        final value = match.group(1)!;
        _variables.putIfAbsent(
          value,
          () => TextEditingController(text: widget.initialValues[value] ?? ''),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _variables.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _bind(String? source) {
    var value = source ?? '';
    for (final entry in _variables.entries) {
      value = value.replaceAll('{{${entry.key}}}', entry.value.text);
    }
    return value;
  }

  Future<void> _run(Workflow workflow) async {
    final missing = _variables.entries
        .where((entry) => entry.value.text.trim().isEmpty)
        .map((entry) => entry.key)
        .toList();
    if (missing.isNotEmpty) {
      setState(() => _error = 'Enter values for: ${missing.join(', ')}');
      return;
    }
    final enabled =
        await _control.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    if (!enabled) {
      if (!mounted) return;
      setState(
        () => _error =
            'Enable TaskMind teaching capture in Android Accessibility settings before running this workflow.',
      );
      await _control.invokeMethod<void>('openAccessibilitySettings');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm workflow run'),
        content: Text(
          'TaskMind will open ${workflow.applicationName} and perform ${workflow.steps.length} reviewed steps using Android Accessibility. Continue only if the values and actions are correct.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Run workflow'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final values = {
      for (final entry in _variables.entries) entry.key: entry.value.text,
    };
    setState(() {
      _running = true;
      _error = null;
      _step = 0;
      _log.clear();
      _reportedFailure = false;
      _stopRequested = false;
    });
    var executionId = 0;
    try {
      final package = await _control.invokeMethod<String>('resolveAppPackage', {
        'query': workflow.applicationName,
      });
      if (package == null || package.isEmpty) {
        throw StateError(
          'Could not find ${workflow.applicationName} on this phone.',
        );
      }
      await _control.invokeMethod<void>('prepareExecution', {
        'package': package,
      });
      final execution = await ref
          .read(workflowExecutionRepositoryProvider)
          .createDeviceExecution(workflow.id, values);
      executionId = execution.id;
      await Future<void>.delayed(const Duration(milliseconds: 900));

      for (var index = 0; index < workflow.steps.length; index++) {
        if (_stopRequested)
          throw StateError('Stopped by user before step ${index + 1}.');
        final item = workflow.steps[index];
        final started = DateTime.now();
        final result = await _control
            .invokeMethod<Map<dynamic, dynamic>>('executeStep', {
              'action': item.action.value,
              'target': item.target ?? item.targetLabel ?? '',
              'targetRole': item.targetRole,
              'value': _bind(item.value),
              'direction': item.direction ?? 'down',
            });
        final ok = result?['ok'] == true;
        final message =
            result?['message']?.toString() ??
            'Android did not return a step result';
        final elapsed = DateTime.now().difference(started).inMilliseconds;
        await ref
            .read(workflowExecutionRepositoryProvider)
            .reportDeviceStep(
              executionId,
              step: index + 1,
              status: ok ? 'completed' : 'failed',
              message: message,
              durationMs: elapsed,
            );
        if (mounted)
          setState(() {
            _step = index + 1;
            _log.add(message);
          });
        if (!ok) {
          _reportedFailure = true;
          throw StateError('Step ${index + 1} stopped safely: $message');
        }
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
      await ref
          .read(workflowExecutionRepositoryProvider)
          .finishDeviceExecution(executionId, success: true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
      if (executionId != 0 && !_reportedFailure) {
        try {
          await ref
              .read(workflowExecutionRepositoryProvider)
              .finishDeviceExecution(
                executionId,
                success: false,
                error: error.toString(),
              );
        } catch (_) {}
      }
    } finally {
      await _control.invokeMethod<void>('stopCapture');
      if (mounted) {
        setState(() => _running = false);
        ref.invalidate(workflowListProvider(const WorkflowFilter()));
        ref.invalidate(executionListProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Run Android workflow')),
    body: FutureBuilder<Workflow>(
      future: _workflowFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load workflow: ${snapshot.error}'),
            ),
          );
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final workflow = snapshot.data!;
        _initVariables(workflow);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              workflow.name,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Target: ${workflow.applicationName} · ${workflow.steps.length} steps',
            ),
            if (_variables.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Values for this run',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final entry in _variables.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    controller: entry.value,
                    enabled: !_running,
                    decoration: InputDecoration(
                      labelText: entry.key.replaceAll('_', ' '),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _running ? null : () => _run(workflow),
              icon: _running
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow),
              label: Text(
                _running
                    ? 'Running $_step/${workflow.steps.length}'
                    : 'Review and run',
              ),
            ),
            if (_running) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _stopRequested = true),
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Stop after current action'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            for (var i = 0; i < _log.length; i++)
              ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(_log[i]),
              ),
          ],
        );
      },
    ),
  );
}
