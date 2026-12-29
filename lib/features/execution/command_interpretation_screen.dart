import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/command.dart';
import '../../providers/command_providers.dart';
import '../../repositories/command_repository.dart';
import '../../providers/workflow_providers.dart';

class CommandInterpretationScreen extends ConsumerStatefulWidget {
  const CommandInterpretationScreen({super.key});

  @override
  ConsumerState<CommandInterpretationScreen> createState() =>
      _CommandInterpretationScreenState();
}

class _CommandInterpretationScreenState
    extends ConsumerState<CommandInterpretationScreen> {
  final _commandController = TextEditingController();
  CommandInterpretResponse? _result;
  String? _error;
  bool _interpreting = false;
  bool _running = false;
  int? _selectedMatchIndex;

  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }

  Future<void> _interpret() async {
    final text = _commandController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _interpreting = true;
      _error = null;
      _result = null;
      _selectedMatchIndex = null;
    });
    try {
      final result = await ref.read(commandRepositoryProvider).interpret(text);
      if (mounted) setState(() => _result = result);
    } on CommandApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not interpret command. Is the backend running?',
        );
    } finally {
      if (mounted) setState(() => _interpreting = false);
    }
  }

  Future<void> _prepareAndRun() async {
    if (_result == null || _selectedMatchIndex == null) return;
    final match = _result!.matches[_selectedMatchIndex!];
    final text = _commandController.text.trim();
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      await ref.read(commandRepositoryProvider).prepareExecution(text);
      final repo = ref.read(workflowExecutionRepositoryProvider);
      await repo.execute(match.workflowId, match.variables);
      if (mounted) setState(() => _running = false);
      if (mounted) Navigator.of(context).pop(true);
    } on CommandApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _running = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error =
              'Could not start workflow execution. Is the backend running?';
          _running = false;
        });
    }
  }

  String _confidenceLabel(double c) {
    if (c >= 0.8) return 'High';
    if (c >= 0.5) return 'Medium';
    return 'Low';
  }

  Color _confidenceColor(BuildContext context, double c) {
    if (c >= 0.8) return Colors.green;
    if (c >= 0.5) return Colors.orange;
    return Theme.of(context).colorScheme.error;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Commands')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Natural-language commands',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Type what you want TaskMind to do. It will match your command to a saved workflow and run it.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.hintColor,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _commandController,
                maxLines: 3,
                enabled: !_interpreting,
                decoration: InputDecoration(
                  labelText: 'What do you want TaskMind to do?',
                  hintText: 'e.g. "open Chrome and go to example.com"',
                  border: const OutlineInputBorder(),
                  suffixIcon: _interpreting
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.auto_awesome),
                          onPressed: _interpreting ? null : _interpret,
                          tooltip: 'Interpret',
                        ),
                ),
                onSubmitted: (_) => _interpret(),
              ),
              const SizedBox(height: 24),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (_result != null) ...[
                _InterpretationResult(
                  result: _result!,
                  confidenceColor: _confidenceColor(
                    context,
                    _result!.confidence,
                  ),
                  confidenceLabel: _confidenceLabel(_result!.confidence),
                  onSelectMatch: (index) =>
                      setState(() => _selectedMatchIndex = index),
                  selectedIndex: _selectedMatchIndex,
                ),
                const SizedBox(height: 20),
                if (_result!.confidence >= 0.5 && _selectedMatchIndex != null)
                  FilledButton.icon(
                    onPressed: _running ? null : _prepareAndRun,
                    icon: _running
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.play_arrow),
                    label: Text(
                      _running ? 'Running workflow...' : 'Run matched workflow',
                    ),
                  )
                else if (_result!.confidence < 0.5)
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.info_outline),
                    label: const Text('Confidence too low to run'),
                  ),
              ] else ...[
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome, size: 48, color: Colors.grey),
                        SizedBox(height: 12),
                        Text('Type a command above, then tap Interpret.'),
                        SizedBox(height: 6),
                        Text(
                          'You need saved workflows for TaskMind to match against.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InterpretationResult extends StatelessWidget {
  const _InterpretationResult({
    required this.result,
    required this.confidenceColor,
    required this.confidenceLabel,
    required this.onSelectMatch,
    required this.selectedIndex,
  });
  final CommandInterpretResponse result;
  final Color confidenceColor;
  final String confidenceLabel;
  final void Function(int) onSelectMatch;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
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
                        'Command: "${result.rawText}"',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: confidenceColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$confidenceLabel confidence · ${(result.confidence * 100).toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: confidenceColor,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (result.action.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Chip(label: Text('Action: ${result.action}')),
                          ],
                          if (result.target.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Chip(label: Text('Target: ${result.target}')),
                          ],
                        ],
                      ),
                      if (result.variables.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: result.variables.entries
                              .map(
                                (e) =>
                                    Chip(label: Text('${e.key}: ${e.value}')),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              'Matching workflows',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (result.matches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No matching workflows found. Teach a workflow first.',
                  ),
                ),
              )
            else
              Column(
                children: result.matches.asMap().entries.map((entry) {
                  final i = entry.key;
                  final m = entry.value;
                  final isSelected = selectedIndex == i;
                  return InkWell(
                    onTap: () => onSelectMatch(i),
                    child: Card(
                      margin: EdgeInsets.zero,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(
                          m.name,
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.platform} · match ${(m.matchScore * 100).toStringAsFixed(0)}%',
                            ),
                            if (m.description.isNotEmpty)
                              Text(
                                m.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Theme.of(context).hintColor,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                        trailing: m.missingVariables.isNotEmpty
                            ? Chip(
                                label: Text(
                                  'Missing: ${m.missingVariables.join(', ')}',
                                ),
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.errorContainer,
                                labelStyle: const TextStyle(fontSize: 10),
                              )
                            : const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              ),
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}
