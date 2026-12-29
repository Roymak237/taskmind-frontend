import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/api_config.dart';
import '../../models/workflow.dart';
import '../../providers/settings_providers.dart';
import '../../providers/workflow_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _backendController = TextEditingController();
  final _apiKeyController = TextEditingController();
  bool? _connected;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _backendController.text = ref.read(settingsProvider).backendUrl;
    _apiKeyController.text = ref.read(settingsProvider).backendApiKey;
    _refreshHealth();
  }

  @override
  void dispose() {
    _backendController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _refreshHealth() async {
    final result = await ref.read(apiClientProvider).checkHealth();
    if (mounted) setState(() => _connected = result);
  }

  Future<void> _testBackend() async {
    setState(() => _testing = true);
    await _refreshHealth();
    if (mounted) setState(() => _testing = false);
  }

  Future<void> _saveBackendUrl() async {
    final url = _backendController.text.trim();
    await ref
        .read(settingsProvider.notifier)
        .update(
          (current) => current.copyWith(
            backendUrl: url,
            backendApiKey: _apiKeyController.text.trim(),
          ),
        );
    await _refreshHealth();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url.isEmpty
                ? 'Backend URL reset to default (${ApiConfig.baseUrl})'
                : 'Backend URL saved: $url',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    return SafeArea(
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
                      'Settings',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Configure connection, defaults, privacy, and appearance.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Backend connection
                    _SectionHeader(
                      icon: Icons.dns_rounded,
                      title: 'Backend connection',
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _connected == true
                                        ? const Color(0xFF16845B)
                                        : _connected == false
                                        ? const Color(0xFFB76518)
                                        : Colors.grey,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  _connected == null
                                      ? 'Checking backend…'
                                      : _connected!
                                      ? 'Backend connected'
                                      : 'Backend offline',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                OutlinedButton.icon(
                                  onPressed: _testing ? null : _testBackend,
                                  icon: _testing
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.refresh_rounded,
                                          size: 16,
                                        ),
                                  label: const Text('Test'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _backendController,
                              decoration: InputDecoration(
                                labelText: 'Backend URL',
                                hintText:
                                    'Leave empty for default (${ApiConfig.baseUrl})',
                                prefixIcon: const Icon(Icons.link_rounded),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                              ),
                              keyboardType: TextInputType.url,
                              autocorrect: false,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _apiKeyController,
                              decoration: InputDecoration(
                                labelText: 'Backend API key',
                                hintText:
                                    'Only required for a protected server',
                                prefixIcon: const Icon(Icons.key_rounded),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                              ),
                              obscureText: true,
                              autocorrect: false,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Example: http://192.168.1.100:8000 — leave empty to use the built-in default for this device.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.hintColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    _backendController.clear();
                                    _saveBackendUrl();
                                  },
                                  child: const Text('Reset to default'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.icon(
                                  onPressed: _saveBackendUrl,
                                  icon: const Icon(
                                    Icons.save_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Save URL'),
                                ),
                              ],
                            ),
                            const Divider(height: 28),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.computer_rounded),
                              title: const Text('Effective backend URL'),
                              subtitle: SelectableText(ApiConfig.baseUrl),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Defaults
                    _SectionHeader(icon: Icons.tune_rounded, title: 'Defaults'),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DropdownButtonFormField<WorkflowPlatform>(
                              initialValue: settings.defaultPlatform,
                              decoration: InputDecoration(
                                labelText: 'Default platform',
                                prefixIcon: const Icon(Icons.devices_rounded),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                              ),
                              items: WorkflowPlatform.values
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        defaultPlatform: value,
                                      ),
                                    );
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Pre-selected platform when creating new workflows.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Privacy & capture
                    _SectionHeader(
                      icon: Icons.privacy_tip_rounded,
                      title: 'Privacy & capture',
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.lock_rounded),
                              title: const Text('Auto-redact sensitive fields'),
                              subtitle: const Text(
                                'Redact password, credential, and payment values during capture',
                              ),
                              value: settings.autoRedactSensitive,
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        autoRedactSensitive: value,
                                      ),
                                    );
                              },
                            ),
                            const Divider(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.school_rounded),
                              title: const Text(
                                'Ask for consent before teaching',
                              ),
                              subtitle: const Text(
                                'Show the consent dialog before each teaching session',
                              ),
                              value: settings.requireConsent,
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        requireConsent: value,
                                      ),
                                    );
                              },
                            ),
                            const Divider(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.insights_rounded),
                              title: const Text('Weekly routine suggestions'),
                              subtitle: const Text(
                                'Summarize repeated, completed TaskMind runs. No background phone monitoring.',
                              ),
                              value: settings.routineInsightsEnabled,
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        routineInsightsEnabled: value,
                                      ),
                                    );
                              },
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(
                                Icons.phone_android_rounded,
                              ),
                              title: const Text('Learn from phone app usage'),
                              subtitle: const Text(
                                'Uses Android Usage Access to summarize weekly app use. Summaries stay on this phone.',
                              ),
                              value: settings.phoneActivityInsightsEnabled,
                              onChanged: (value) => ref
                                  .read(settingsProvider.notifier)
                                  .update(
                                    (current) => current.copyWith(
                                      phoneActivityInsightsEnabled: value,
                                    ),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Data & cleanup
                    _SectionHeader(
                      icon: Icons.cleaning_services_rounded,
                      title: 'Data & cleanup',
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.auto_delete_rounded),
                              title: const Text('Auto-cleanup old sessions'),
                              subtitle: const Text(
                                'Automatically delete teaching sessions older than the retention period',
                              ),
                              value: settings.autoCleanupSessions,
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        autoCleanupSessions: value,
                                      ),
                                    );
                              },
                            ),
                            const Divider(),
                            const SizedBox(height: 8),
                            Text(
                              'Session retention: ${settings.sessionRetentionDays} days',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Slider(
                              value: settings.sessionRetentionDays.toDouble(),
                              min: 1,
                              max: 365,
                              divisions: 364,
                              label: '${settings.sessionRetentionDays} days',
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) => current.copyWith(
                                        sessionRetentionDays: value.round(),
                                      ),
                                    );
                              },
                            ),
                            Text(
                              'Sessions older than this are removed when auto-cleanup is enabled.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Appearance
                    _SectionHeader(
                      icon: Icons.palette_rounded,
                      title: 'Appearance',
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DropdownButtonFormField<ThemeMode>(
                              initialValue: settings.themeMode,
                              decoration: InputDecoration(
                                labelText: 'Theme',
                                prefixIcon: const Icon(
                                  Icons.brightness_6_rounded,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: ThemeMode.system,
                                  child: Text('System'),
                                ),
                                DropdownMenuItem(
                                  value: ThemeMode.light,
                                  child: Text('Light'),
                                ),
                                DropdownMenuItem(
                                  value: ThemeMode.dark,
                                  child: Text('Dark'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) =>
                                          current.copyWith(themeMode: value),
                                    );
                              },
                            ),
                            const Divider(height: 24),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(
                                Icons.density_small_rounded,
                              ),
                              title: const Text('Compact mode'),
                              subtitle: const Text(
                                'Reduce spacing for denser layouts',
                              ),
                              value: settings.compactMode,
                              onChanged: (value) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      (current) =>
                                          current.copyWith(compactMode: value),
                                    );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // About
                    _SectionHeader(icon: Icons.info_rounded, title: 'About'),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.apps_rounded),
                              title: Text('TaskMind'),
                              subtitle: Text('Version 0.1.0+1'),
                            ),
                            const Divider(),
                            const ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.description_rounded),
                              title: Text('Description'),
                              subtitle: Text(
                                'Teach browser workflows by demonstration, review inferred steps, and replay them with Playwright.',
                              ),
                            ),
                            const Divider(),
                            const ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.support_agent_rounded),
                              title: Text('Support'),
                              subtitle: Text(
                                'Report issues at the project repository.',
                              ),
                            ),
                            const Divider(height: 20),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Reset settings?'),
                                    content: const Text(
                                      'All settings will return to their defaults.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Reset'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed == true && mounted) {
                                  await ref
                                      .read(settingsProvider.notifier)
                                      .reset();
                                  if (mounted) {
                                    _backendController.clear();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Settings reset to defaults',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.restore_rounded),
                              label: const Text('Reset all settings'),
                            ),
                          ],
                        ),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.primary, size: 22),
        const SizedBox(width: 10),
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
