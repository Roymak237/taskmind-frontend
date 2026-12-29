import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../models/workflow_execution.dart';
import '../../providers/workflow_providers.dart';
import '../assistant/routine_assistant_screen.dart';
import '../execution/command_interpretation_screen.dart';
import '../execution/workflow_execution_history_screen.dart';
import '../execution/workflow_execution_screen.dart';
import '../help/help_screen.dart';
import '../settings/settings_screen.dart';
import '../teaching/teaching_screen.dart';
import '../workflows/workflow_library_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _selected = 0;
  bool? _connected;

  static const _sections = [
    'Dashboard',
    'Teach',
    'Workflows',
    'Execute',
    'History',
    'Settings',
    'Commands',
    'Assistant',
  ];
  static const _icons = [
    Icons.space_dashboard_rounded,
    Icons.school_rounded,
    Icons.account_tree_rounded,
    Icons.play_circle_rounded,
    Icons.history_rounded,
    Icons.settings_rounded,
    Icons.auto_awesome_rounded,
    Icons.insights_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _refreshHealth();
  }

  Future<void> _refreshHealth() async {
    final result = await ref.read(apiClientProvider).checkHealth();
    if (mounted) setState(() => _connected = result);
  }

  void _goTo(int index) => setState(() => _selected = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/taskmind.png',
                width: wide ? 38 : 32,
                height: wide ? 38 : 32,
                fit: BoxFit.cover,
                cacheWidth: 192,
                semanticLabel: 'TaskMind logo',
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'TaskMind',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        actions: [
          _ConnectionPill(
            compact: !wide,
            connected: _connected,
            onRefresh: _refreshHealth,
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Help & Guide',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HelpScreen())),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: wide
          ? null
          : NavigationDrawer(
              selectedIndex: _selected,
              onDestinationSelected: (index) {
                _goTo(index);
                Navigator.of(context).pop();
              },
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 18),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/taskmind.png',
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          cacheWidth: 192,
                          semanticLabel: 'TaskMind logo',
                        ),
                      ),
                      const SizedBox(width: 11),
                      const Text(
                        'TaskMind',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 10),
                ...List.generate(
                  _sections.length,
                  (i) => NavigationDrawerDestination(
                    icon: Icon(_icons[i]),
                    label: Text(_sections[i]),
                  ),
                ),
              ],
            ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selected,
                  onDestinationSelected: _goTo,
                  destinations: List.generate(
                    _sections.length,
                    (i) => NavigationRailDestination(
                      icon: Icon(_icons[i]),
                      label: Text(_sections[i]),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _content()),
              ],
            )
          : _content(),
    );
  }

  Widget _content() {
    switch (_selected) {
      case 1:
        return const TeachingScreen();
      case 2:
        return const WorkflowLibraryScreen();
      case 3:
        return const WorkflowExecutionScreen();
      case 4:
        return const WorkflowExecutionHistoryScreen();
      case 5:
        return const SettingsScreen();
      case 6:
        return const CommandInterpretationScreen();
      case 7:
        return const RoutineAssistantScreen();
      default:
        return _dashboardHome();
    }
  }

  Widget _dashboardHome() {
    final workflowsAsync = ref.watch(
      workflowListProvider(const WorkflowFilter()),
    );
    final executionsAsync = ref.watch(executionListProvider);
    final workflows = workflowsAsync.asData?.value ?? const <Workflow>[];
    final executions =
        executionsAsync.asData?.value ?? const <WorkflowExecutionSummary>[];
    final List<WorkflowExecutionSummary> recent = [...executions]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 620;
        final columns = width >= 1050
            ? 4
            : width >= 740
            ? 3
            : width >= 340
            ? 2
            : 1;
        final actionColumns = width >= 1050
            ? 4
            : width >= 560
            ? 2
            : width >= 320
            ? 2
            : 1;
        final padding = compact ? 18.0 : 32.0;
        final theme = Theme.of(context);

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(padding, 22, padding, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _WelcomeBanner(
                    compact: compact,
                    onTeach: () => _goTo(1),
                    onWorkflows: () => _goTo(2),
                  ),
                  const SizedBox(height: 24),
                  GridView.count(
                    crossAxisCount: columns,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: width < 600 ? 1.6 : 2.25,
                    children: [
                      _MetricCard(
                        icon: Icons.account_tree_rounded,
                        label: 'Saved workflows',
                        value: workflowsAsync.isLoading
                            ? '—'
                            : workflowsAsync.hasError
                            ? '—'
                            : '${workflows.length}',
                        color: const Color(0xFF5365E8),
                        onTap: () => _goTo(2),
                      ),
                      _MetricCard(
                        icon: Icons.play_circle_outline_rounded,
                        label: 'Runs recorded',
                        value: executionsAsync.isLoading
                            ? '—'
                            : executionsAsync.hasError
                            ? '—'
                            : '${executions.length}',
                        color: const Color(0xFF1B9A75),
                        onTap: () => _goTo(4),
                      ),
                      _MetricCard(
                        icon: Icons.phone_android_rounded,
                        label: 'Android workflows',
                        value:
                            workflowsAsync.isLoading || workflowsAsync.hasError
                            ? '—'
                            : '${workflows.where((item) => item.platform == WorkflowPlatform.android).length}',
                        color: const Color(0xFFB16A28),
                        onTap: () => _goTo(2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Quick actions',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: actionColumns,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: compact ? 1.0 : 1.65,
                    children: [
                      _QuickAction(
                        icon: Icons.school_rounded,
                        title: 'Teach a task',
                        subtitle: 'Capture steps and save a workflow',
                        color: const Color(0xFF5365E8),
                        onTap: () => _goTo(1),
                      ),
                      _QuickAction(
                        icon: Icons.play_arrow_rounded,
                        title: 'Run a workflow',
                        subtitle: 'Choose a saved automation',
                        color: const Color(0xFF1B9A75),
                        onTap: () => _goTo(3),
                      ),
                      _QuickAction(
                        icon: Icons.insights_rounded,
                        title: 'Routine insights',
                        subtitle: 'Review patterns and suggestions',
                        color: const Color(0xFF8B58C7),
                        onTap: () => _goTo(7),
                      ),
                      _QuickAction(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Describe a task',
                        subtitle: 'Turn a request into workflow steps',
                        color: const Color(0xFFBE7A28),
                        onTap: () => _goTo(6),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Recent activity',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          ref.invalidate(executionListProvider);
                          _goTo(4);
                        },
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: const Text('View history'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _RecentActivity(
                    loading: executionsAsync.isLoading,
                    hasError: executionsAsync.hasError,
                    executions: recent.take(4).toList(),
                    onRetry: () => ref.invalidate(executionListProvider),
                    onHistory: () => _goTo(4),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({
    required this.compact,
    required this.onTeach,
    required this.onWorkflows,
  });

  final bool compact;
  final VoidCallback onTeach;
  final VoidCallback onWorkflows;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(30),
          ),
          child: const Text(
            'YOUR AUTOMATION WORKSPACE',
            style: TextStyle(
              color: Color(0xFFD9E1FF),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Make your everyday tasks easier.',
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 26 : 34,
            height: 1.08,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Teach a task once, review the steps, then run it when you need it.',
          style: TextStyle(
            color: Color(0xFFE2E7FF),
            height: 1.45,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: onTeach,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Teach a task'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF343EAA),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: onWorkflows,
              icon: const Icon(Icons.account_tree_rounded),
              label: const Text('My workflows'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0x77FFFFFF)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 22 : 32),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF303B9C), Color(0xFF5869E8), Color(0xFF467EBD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4257B8).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(child: content),
          if (!compact) ...[
            const SizedBox(width: 24),
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 56,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.hintColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity({
    required this.loading,
    required this.hasError,
    required this.executions,
    required this.onRetry,
    required this.onHistory,
  });

  final bool loading;
  final bool hasError;
  final List<WorkflowExecutionSummary> executions;
  final VoidCallback onRetry;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return const Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (hasError) {
      return Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.sync_problem_rounded),
          title: const Text('Activity could not be loaded'),
          subtitle: const Text('Tap to try again.'),
          trailing: IconButton(
            tooltip: 'Retry',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      );
    }
    if (executions.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.hourglass_empty_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nothing here yet',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 3),
                    Text('Run a workflow and its progress will appear here.'),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < executions.length; i++) ...[
            _ActivityTile(execution: executions[i], onTap: onHistory),
            if (i != executions.length - 1)
              const Divider(height: 1, indent: 68, endIndent: 16),
          ],
          if (executions.length == 4)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: TextButton(
                  onPressed: onHistory,
                  child: const Text('See all activity'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.execution, required this.onTap});

  final WorkflowExecutionSummary execution;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = switch (execution.status) {
      WorkflowExecutionStatus.completed => const Color(0xFF16845B),
      WorkflowExecutionStatus.failed => theme.colorScheme.error,
      WorkflowExecutionStatus.running => const Color(0xFF466BD6),
      WorkflowExecutionStatus.cancelled => const Color(0xFF8A6A47),
      WorkflowExecutionStatus.pending => theme.colorScheme.outline,
    };
    final statusIcon = switch (execution.status) {
      WorkflowExecutionStatus.completed => Icons.check_circle_rounded,
      WorkflowExecutionStatus.failed => Icons.error_rounded,
      WorkflowExecutionStatus.running => Icons.play_circle_fill_rounded,
      WorkflowExecutionStatus.cancelled => Icons.cancel_rounded,
      WorkflowExecutionStatus.pending => Icons.schedule_rounded,
    };

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(statusIcon, color: statusColor, size: 20),
      ),
      title: Text(
        execution.workflowName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${execution.status.label} · ${_relativeTime(execution.startedAt)}',
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

String _relativeTime(DateTime time) {
  final difference = DateTime.now().difference(time.toLocal());
  if (difference.inMinutes < 1) return 'just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m ago';
  if (difference.inDays < 1) return '${difference.inHours}h ago';
  if (difference.inDays == 1) return 'yesterday';
  if (difference.inDays < 7) return '${difference.inDays}d ago';
  return '${time.toLocal().month}/${time.toLocal().day}/${time.toLocal().year}';
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({
    required this.compact,
    required this.connected,
    required this.onRefresh,
  });

  final bool compact;
  final bool? connected;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final color = connected == true
        ? const Color(0xFF16845B)
        : const Color(0xFFB76518);
    final label = connected == null
        ? 'Checking backend'
        : connected!
        ? 'Backend connected'
        : 'Backend offline';
    return Tooltip(
      message: connected == true
          ? 'Backend connected · tap to check again'
          : 'Backend status · tap to check again',
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onRefresh,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 11,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (connected == null)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(
                  connected!
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  color: color,
                  size: 16,
                ),
              if (!compact) ...[
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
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
