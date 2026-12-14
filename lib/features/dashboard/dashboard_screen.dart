import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/workflow_providers.dart';
import '../../core/config/api_config.dart';
import '../workflows/workflow_library_screen.dart';
import '../teaching/teaching_screen.dart';
import '../execution/workflow_execution_screen.dart';
import '../execution/workflow_execution_history_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _selected = 0;
  bool? _connected;
  static const _sections = ['Dashboard', 'Teach', 'Workflows', 'Execute', 'History', 'Settings'];
  static const _icons = [Icons.space_dashboard_rounded, Icons.school_rounded, Icons.account_tree_rounded,
    Icons.play_circle_rounded, Icons.history_rounded, Icons.settings_rounded];

  @override
  void initState() { super.initState(); _refreshHealth(); }
  Future<void> _refreshHealth() async {
    final result = await ref.read(apiClientProvider).checkHealth();
    if (mounted) setState(() => _connected = result);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return Scaffold(
      appBar: AppBar(title: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(
          'assets/taskmind.png', width: 44, height: 44, fit: BoxFit.cover, cacheWidth: 192,
          semanticLabel: 'TaskMind logo',
        )),
        const SizedBox(width: 11), const Text('TaskMind', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.4)),
      ]), actions: [_ConnectionPill(compact: !wide, connected: _connected, onRefresh: _refreshHealth), const SizedBox(width: 14)]),
      drawer: wide ? null : NavigationDrawer(
        selectedIndex: _selected,
        onDestinationSelected: (index) {
          setState(() => _selected = index);
          Navigator.of(context).pop();
        },
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(24, 20, 16, 18), child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(
              'assets/taskmind.png', width: 44, height: 44, fit: BoxFit.cover, cacheWidth: 192,
              semanticLabel: 'TaskMind logo',
            )),
            const SizedBox(width: 11),
            const Text('TaskMind', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          ])),
          const Divider(height: 1),
          const SizedBox(height: 10),
          ...List.generate(_sections.length, (i) => NavigationDrawerDestination(
            icon: Icon(_icons[i]), label: Text(_sections[i]))),
        ],
      ),
      body: wide ? Row(children: [
        NavigationRail(selectedIndex: _selected, onDestinationSelected: (i) => setState(() => _selected = i),
          destinations: List.generate(_sections.length, (i) => NavigationRailDestination(icon: Icon(_icons[i]), label: Text(_sections[i])))),
        const VerticalDivider(width: 1), Expanded(child: _content(context)),
      ]) : _content(context),
    );
  }

  Widget _content(BuildContext context) {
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
        return const _SettingsPlaceholder();
      default:
        return _dashboardHome(context);
    }
  }

  Widget _dashboardHome(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return LayoutBuilder(builder: (context, constraints) {
      final isCompact = constraints.maxWidth < 620;
      final columns = constraints.maxWidth >= 1080
          ? 4
          : constraints.maxWidth >= 760
              ? 3
              : constraints.maxWidth >= 500
                  ? 2
                  : 1;
      return SingleChildScrollView(
        padding: EdgeInsets.all(isCompact ? 20 : 36),
        child: Center(child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isCompact ? double.infinity : 1200),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Hero section
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primary, const Color(0xFF3438A5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('🧠', style: TextStyle(fontSize: 48)),
                        const SizedBox(height: 20),
                        Text('Welcome back,',
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text('TaskMind',
                          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1)),
                        const SizedBox(height: 8),
                        Text('Teach a supported browser task, review the inferred steps, and save a workflow draft.',
                          style: const TextStyle(color: Color(0xFFE4E5FF), fontSize: 16, height: 1.5)),
                      ],
                    ),
                  ),
                  if (!isCompact) const Padding(
                    padding: EdgeInsets.only(left: 32),
                    child: Icon(Icons.auto_awesome_rounded, color: Colors.white70, size: 96),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Quick actions
            Text('Quick actions', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                mainAxisExtent: 184,
              ),
              itemCount: _quickActions.length,
              itemBuilder: (context, index) {
                final action = _quickActions[index];
                return _ActionCard(
                  icon: action['icon'] as IconData,
                  label: action['label'] as String,
                  subtitle: action['subtitle'] as String,
                  color: action['color'] as Color,
                  onTap: action['onTap'] as VoidCallback,
                );
              },
            ),
            const SizedBox(height: 32),

            // Connection status
            _StatusBar(connected: _connected, onRefresh: _refreshHealth),
            const SizedBox(height: 32),

            // Teaching preview
            _TeachingPreview(connected: _connected == true, onStart: () => setState(() => _selected = 1)),
            const SizedBox(height: 32),

            // What's next
            _WhatsNextCard(),
          ]),
        ),
      ),
    );
  });
  }

  List<Map<String, dynamic>> get _quickActions {
    return [
      {
        'icon': Icons.school_rounded,
        'label': 'Start Teaching',
        'subtitle': 'Capture browser actions',
        'color': const Color(0xFF4F46E5),
        'onTap': () => setState(() => _selected = 1),
      },
      {
        'icon': Icons.account_tree_rounded,
        'label': 'View Workflows',
        'subtitle': 'Your saved workflows',
        'color': const Color(0xFF059669),
        'onTap': () => setState(() => _selected = 2),
      },
      {
        'icon': Icons.play_circle_rounded,
        'label': 'Execute',
        'subtitle': 'Automation execution is coming later',
        'color': const Color(0xFFD97706),
        'onTap': () => setState(() => _selected = 3),
      },
      {
        'icon': Icons.history_rounded,
        'label': 'History',
        'subtitle': 'Past executions',
        'color': const Color(0xFF7C3AED),
        'onTap': () => setState(() => _selected = 4),
      },
    ];
  }
}

class _SettingsPlaceholder extends StatelessWidget {
  const _SettingsPlaceholder();

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('Settings', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Current connection configuration', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
                  const SizedBox(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.dns_rounded),
                    title: const Text('Backend API'),
                    subtitle: SelectableText(ApiConfig.baseUrl),
                  ),
                  const Divider(),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.info_outline_rounded),
                    title: Text('Automation availability'),
                    subtitle: Text('Workflow execution and native desktop/mobile automation are not implemented yet.'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({required this.compact, required this.connected, required this.onRefresh});
  final bool compact;
  final bool? connected; final VoidCallback onRefresh;
  @override
  Widget build(BuildContext context) {
    final color = connected == true ? const Color(0xFF16845B) : const Color(0xFFB76518);
    if (compact) {
      return Tooltip(
        message: connected == true ? 'Backend connected · tap to check again' : 'Backend offline · tap to retry',
        child: IconButton(
          onPressed: onRefresh,
          icon: Icon(connected == true ? Icons.check_circle : Icons.error_outline, color: color),
        ),
      );
    }
    final label = connected == null
        ? 'Checking backend'
        : connected! ? 'Backend connected' : 'Backend offline';
    return Tooltip(message: 'Tap to check again', child: InkWell(borderRadius: BorderRadius.circular(30), onTap: onRefresh,
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (connected == null) SizedBox(width: 9, height: 9, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          else Icon(connected! ? Icons.check_circle : Icons.error_outline, color: color, size: 16),
          const SizedBox(width: 7), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
        ]))));
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _ActionCard({required this.icon, required this.label, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 16),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  final bool? connected;
  final VoidCallback onRefresh;
  const _StatusBar({required this.connected, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = connected == true ? const Color(0xFF16845B) : const Color(0xFFB76518);
    final icon = connected == true ? Icons.cloud_done_rounded : Icons.cloud_off_rounded;
    final label = connected == null ? 'Checking backend...' : connected! ? 'Backend connected' : 'Backend offline';
    return Card(
      child: Padding(padding: const EdgeInsets.all(20), child: LayoutBuilder(builder: (context, constraints) {
        final statusIcon = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color, size: 24),
        );
        final statusText = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 2),
          Text(connected == true ? 'Ready to teach and manage workflows.' : 'Start the backend server to enable all features.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
        ]);
        final refreshButton = OutlinedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Check Again'),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
        );

        if (constraints.maxWidth < 430) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [statusIcon, const SizedBox(width: 14), Expanded(child: statusText)]),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: refreshButton),
          ]);
        }
        return Row(children: [
          statusIcon,
          const SizedBox(width: 16),
          Expanded(child: statusText),
          refreshButton,
        ]);
      })),
    );
  }
}

class _TeachingPreview extends StatelessWidget {
  final bool connected;
  final VoidCallback onStart;
  const _TeachingPreview({required this.connected, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(child: Text('How teaching works', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              ],
            ),
            const SizedBox(height: 20),
            _TeachingStep(
              number: '1',
              title: 'Consent & URL',
              description: 'Give consent and enter the website you want to teach.',
            ),
            const SizedBox(height: 16),
            _TeachingStep(
              number: '2',
              title: 'Perform your task',
              description: 'Use the embedded Android browser or the visible Windows browser window.',
            ),
            const SizedBox(height: 16),
            _TeachingStep(
              number: '3',
              title: 'Review and save',
              description: 'Inspect inferred steps, mark variables, then save a workflow.',
            ),
            const SizedBox(height: 20),
            if (!connected) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: theme.colorScheme.onErrorContainer, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Backend must be running to save workflows. Start uvicorn on port 8000.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer)),
                    ),
                  ],
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.school_rounded),
                  label: const Text('Start Teaching Now'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TeachingStep extends StatelessWidget {
  final String number;
  final String title;
  final String description;
  const _TeachingStep({required this.number, required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
          child: Center(child: Text(number, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14))),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
            ],
          ),
        ),
      ],
    );
  }
}

class _WhatsNextCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.lightbulb_rounded, color: theme.colorScheme.primary, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Coming later: Command and execution', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('This phase creates reviewed workflow drafts. TaskMind does not run them yet.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
