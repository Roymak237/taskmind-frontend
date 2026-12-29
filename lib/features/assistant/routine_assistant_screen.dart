import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_providers.dart';
import '../../providers/workflow_providers.dart';
import '../workflows/workflow_details_screen.dart';

class RoutineAssistantScreen extends ConsumerStatefulWidget {
  const RoutineAssistantScreen({super.key});

  @override
  ConsumerState<RoutineAssistantScreen> createState() =>
      _RoutineAssistantScreenState();
}

class _RoutineAssistantScreenState extends ConsumerState<RoutineAssistantScreen>
    with WidgetsBindingObserver {
  static const _android = MethodChannel('taskmind/native_teaching');
  late Future<Map<String, dynamic>> _summary;
  bool _usageAccess = false;
  bool _usageLoading = false;
  String? _usageError;
  List<Map<String, dynamic>> _phonePatterns = const [];
  List<Map<String, dynamic>> _androidWorkflows = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _summary = _load();
    if (ref.read(settingsProvider).phoneActivityInsightsEnabled) {
      _refreshPhoneUsage();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(settingsProvider).phoneActivityInsightsEnabled) {
      _refreshPhoneUsage();
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final response = await ref
        .read(apiClientProvider)
        .dio
        .get<Map<String, dynamic>>(
          '/api/v1/assistant/routines',
          queryParameters: {'days': 28},
        );
    return response.data ?? const {};
  }

  void _refresh() => setState(() => _summary = _load());

  Future<void> _openUsageAccess() async {
    final enabled = ref.read(settingsProvider).phoneActivityInsightsEnabled;
    if (!enabled) {
      await ref
          .read(settingsProvider.notifier)
          .update(
            (current) => current.copyWith(phoneActivityInsightsEnabled: true),
          );
    }
    try {
      await _android.invokeMethod<void>('openUsageAccessSettings');
    } on PlatformException catch (error) {
      if (mounted) setState(() => _usageError = error.message ?? error.code);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _usageError =
              'Phone app usage insights are available on Android only.',
        );
      }
    }
  }

  Future<void> _refreshPhoneUsage() async {
    if (_usageLoading) return;
    setState(() {
      _usageLoading = true;
      _usageError = null;
    });
    try {
      final hasAccess =
          await _android.invokeMethod<bool>('hasUsageAccess') ?? false;
      if (!hasAccess) {
        if (mounted) setState(() => _usageAccess = false);
        return;
      }
      final rawPatterns =
          await _android.invokeMethod<List<dynamic>>('getUsagePatterns') ??
          const [];
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<List<dynamic>>(
            '/workflows',
            queryParameters: {'platform': 'android', 'limit': 200},
          );
      if (!mounted) return;
      setState(() {
        _usageAccess = true;
        _phonePatterns = rawPatterns
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
        _androidWorkflows = (response.data ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
      });
    } on PlatformException catch (error) {
      if (mounted) setState(() => _usageError = error.message ?? error.code);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _usageError =
              'Phone app usage insights are available on Android only.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _usageError = 'Could not read weekly app usage: $error');
      }
    } finally {
      if (mounted) setState(() => _usageLoading = false);
    }
  }

  Map<String, dynamic>? _workflowFor(Map<String, dynamic> app) {
    final package = (app['package_name'] ?? '').toString().toLowerCase();
    final label = (app['app_name'] ?? '').toString().toLowerCase();
    for (final workflow in _androidWorkflows) {
      final target = (workflow['application_name'] ?? '')
          .toString()
          .toLowerCase();
      if (target == package || target == label) return workflow;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Routine assistant',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'TaskMind can learn from your phone app usage and saved workflows. It asks you to review before running anything.',
          ),
          const SizedBox(height: 18),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.phone_android_rounded),
              title: const Text('Learn from phone app usage'),
              subtitle: const Text(
                'Read weekly foreground-use summaries on this phone. Android Usage Access is required; app names and usage summaries are not uploaded.',
              ),
              value: settings.phoneActivityInsightsEnabled,
              onChanged: (enabled) async {
                await ref
                    .read(settingsProvider.notifier)
                    .update(
                      (current) => current.copyWith(
                        phoneActivityInsightsEnabled: enabled,
                      ),
                    );
                if (!enabled) {
                  setState(() {
                    _usageAccess = false;
                    _phonePatterns = const [];
                  });
                } else {
                  await _openUsageAccess();
                }
              },
            ),
          ),
          if (settings.phoneActivityInsightsEnabled) ...[
            if (!_usageAccess)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Allow TaskMind under Android Settings → Usage Access. Android requires this separate permission for app activity summaries.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _openUsageAccess,
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Open Usage Access settings'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_usageLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_usageError != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_usageError!),
                ),
              )
            else if (_phonePatterns.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'No app was used on at least two of the last seven days yet. Reopen Assistant later to refresh.',
                  ),
                ),
              )
            else ...[
              const SizedBox(height: 10),
              Text(
                'Apps you use regularly',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              for (final app in _phonePatterns)
                _PhonePatternCard(
                  app: app,
                  workflow: _workflowFor(app),
                  onReview: (workflowId) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          WorkflowDetailsScreen(workflowId: workflowId),
                    ),
                  ),
                ),
            ],
          ],
          const SizedBox(height: 18),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.insights_rounded),
              title: const Text('Weekly workflow suggestions'),
              subtitle: const Text(
                'Summarize repeated completed TaskMind runs from the last 28 days.',
              ),
              value: settings.routineInsightsEnabled,
              onChanged: (value) => ref
                  .read(settingsProvider.notifier)
                  .update(
                    (current) =>
                        current.copyWith(routineInsightsEnabled: value),
                  ),
            ),
          ),
          if (settings.routineInsightsEnabled)
            FutureBuilder<Map<String, dynamic>>(
              future: _summary,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            'Could not load completed workflow patterns: ${snapshot.error}',
                          ),
                          TextButton.icon(
                            onPressed: _refresh,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final patterns =
                    (snapshot.data?['patterns'] as List<dynamic>?) ?? const [];
                if (patterns.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('No repeated completed workflows yet.'),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final raw in patterns)
                      _CompletedPatternCard(
                        item: Map<String, dynamic>.from(raw as Map),
                        onReview: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => WorkflowDetailsScreen(
                              workflowId: raw['workflow_id'] as int,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _PhonePatternCard extends StatelessWidget {
  const _PhonePatternCard({
    required this.app,
    required this.workflow,
    required this.onReview,
  });
  final Map<String, dynamic> app;
  final Map<String, dynamic>? workflow;
  final ValueChanged<int> onReview;

  @override
  Widget build(BuildContext context) {
    final name = app['app_name']?.toString() ?? 'App';
    final days = app['days_used'] ?? 0;
    final minutes = app['foreground_minutes'] ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Used on $days of the last 7 days · about $minutes foreground minutes.',
            ),
            const SizedBox(height: 8),
            if (workflow case final item?) ...[
              Text(
                'You use $name regularly. Would you like TaskMind to run “${item['name']}”?',
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => onReview(item['id'] as int),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Review and confirm'),
              ),
            ] else
              const Text(
                'Teach and save a workflow for this app to get a review-before-run suggestion.',
              ),
          ],
        ),
      ),
    );
  }
}

class _CompletedPatternCard extends StatelessWidget {
  const _CompletedPatternCard({required this.item, required this.onReview});
  final Map<String, dynamic> item;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(item['workflow_name']?.toString() ?? 'Workflow'),
      subtitle: Text(
        'Completed ${item['successful_runs']} times in 28 days, ${item['pattern']}.',
      ),
      trailing: IconButton(
        onPressed: onReview,
        tooltip: 'Review workflow',
        icon: const Icon(Icons.visibility_outlined),
      ),
    ),
  );
}
