import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';
import '../../repositories/workflow_repository.dart';
import '../../shared/widgets/date_label.dart';
import '../../shared/widgets/workflow_platform_badge.dart';
import 'workflow_details_screen.dart';
import 'workflow_form_screen.dart';

class WorkflowLibraryScreen extends ConsumerStatefulWidget {
  const WorkflowLibraryScreen({super.key});

  @override
  ConsumerState<WorkflowLibraryScreen> createState() =>
      _WorkflowLibraryScreenState();
}

class _WorkflowLibraryScreenState extends ConsumerState<WorkflowLibraryScreen> {
  final _searchController = TextEditingController();
  Timer? _searchTimer;
  String _search = '';
  WorkflowPlatform? _platform;

  WorkflowFilter get _filter =>
      WorkflowFilter(search: _search, platform: _platform);

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  Future<void> _createWorkflow() async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const WorkflowFormScreen()));
    if (saved == true) ref.invalidate(workflowListProvider(_filter));
  }

  Future<void> _importWorkflow() async {
    final controller = TextEditingController();
    final document = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import workflow JSON'),
        content: SizedBox(
          width: 560,
          child: TextField(
            controller: controller,
            minLines: 8,
            maxLines: 16,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              hintText: 'Paste a TaskMind workflow export',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (document == null || document.trim().isEmpty || !mounted) return;
    try {
      final decoded = jsonDecode(document);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('The export must be a JSON object.');
      }
      final workflow = await ref
          .read(workflowRepositoryProvider)
          .importWorkflow(decoded);
      ref.invalidate(workflowListProvider(_filter));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Imported “${workflow.name}”.')));
      }
    } on FormatException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid workflow JSON: ${error.message}')),
        );
    } on WorkflowApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openWorkflow(Workflow workflow) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WorkflowDetailsScreen(workflowId: workflow.id),
      ),
    );
    if (mounted) ref.invalidate(workflowListProvider(_filter));
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final workflows = ref.watch(workflowListProvider(filter));
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1150
        ? 3
        : width >= 760
        ? 2
        : 1;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final contentWidth = constraints.maxWidth - (compact ? 36 : 60);
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 18 : 30),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Workflow Library',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Create and organize the workflows you want TaskMind to remember.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(context).hintColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(width: 16),
                          OutlinedButton.icon(
                            onPressed: _importWorkflow,
                            icon: const Icon(Icons.file_download_outlined),
                            label: const Text('Import JSON'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _createWorkflow,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Create workflow'),
                          ),
                        ],
                      ],
                    ),
                    if (compact) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _importWorkflow,
                              icon: const Icon(Icons.file_download_outlined),
                              label: const Text('Import JSON'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _createWorkflow,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create workflow'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: compact ? contentWidth : 390,
                          child: TextField(
                            controller: _searchController,
                            onChanged: _searchChanged,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (value) {
                              _searchTimer?.cancel();
                              setState(() => _search = value.trim());
                            },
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
                        ),
                        SizedBox(
                          width: compact ? contentWidth : 210,
                          child: DropdownButtonFormField<WorkflowPlatform?>(
                            initialValue: _platform,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Platform',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              filled: true,
                            ),
                            items: [
                              const DropdownMenuItem<WorkflowPlatform?>(
                                value: null,
                                child: Text('All platforms'),
                              ),
                              ...WorkflowPlatform.values.map(
                                (platform) =>
                                    DropdownMenuItem<WorkflowPlatform?>(
                                      value: platform,
                                      child: Text(platform.label),
                                    ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _platform = value),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    workflows.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (error, _) => _LoadError(
                        message: error.toString(),
                        onRetry: () =>
                            ref.invalidate(workflowListProvider(filter)),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return _EmptyState(
                            filtered:
                                filter.search.isNotEmpty ||
                                filter.platform != null,
                            onCreate: _createWorkflow,
                            onClear: () {
                              _searchController.clear();
                              setState(() {
                                _search = '';
                                _platform = null;
                              });
                            },
                          );
                        }
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: items.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                mainAxisExtent: 205,
                              ),
                          itemBuilder: (context, index) => _WorkflowCard(
                            workflow: items[index],
                            onTap: () => _openWorkflow(items[index]),
                          ),
                        );
                      },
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

class _WorkflowCard extends StatelessWidget {
  const _WorkflowCard({required this.workflow, required this.onTap});
  final Workflow workflow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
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
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              workflow.description?.isNotEmpty == true
                  ? workflow.description!
                  : workflow.applicationName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
            const Spacer(),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                WorkflowPlatformBadge(platform: workflow.platform),
                Text(
                  '${workflow.steps.length} ${workflow.steps.length == 1 ? 'step' : 'steps'}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 13,
                  color: Theme.of(context).hintColor,
                ),
                const SizedBox(width: 6),
                Text(
                  'Created ${dateLabel(workflow.createdAt)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
                ),
                const Spacer(),
                Text(
                  workflow.status,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Card(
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
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filtered,
    required this.onCreate,
    required this.onClear,
  });
  final bool filtered;
  final VoidCallback onCreate;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Column(
        children: [
          Icon(
            filtered ? Icons.search_off_rounded : Icons.account_tree_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            filtered
                ? 'No matching workflows'
                : 'Your workflow library is empty',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Try another search or platform filter.'
                : 'Create a workflow to start organizing your tasks.',
          ),
          const SizedBox(height: 14),
          if (filtered)
            OutlinedButton(
              onPressed: onClear,
              child: const Text('Clear filters'),
            )
          else
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create workflow'),
            ),
        ],
      ),
    ),
  );
}
