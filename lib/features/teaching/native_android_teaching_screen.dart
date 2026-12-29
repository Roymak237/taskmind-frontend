import 'dart:async';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/native_android_teaching.dart';
import '../../providers/native_android_teaching_providers.dart';
import '../../repositories/native_android_teaching_repository.dart';
import '../../shared/widgets/date_label.dart';
import 'workflow_draft_review_screen.dart';

class NativeAndroidTeachingScreen extends ConsumerStatefulWidget {
  const NativeAndroidTeachingScreen({super.key});

  @override
  ConsumerState<NativeAndroidTeachingScreen> createState() =>
      _NativeAndroidTeachingScreenState();
}

class _NativeAndroidTeachingScreenState
    extends ConsumerState<NativeAndroidTeachingScreen> {
  static const _nativeControl = MethodChannel('taskmind/native_teaching');
  static const _nativeEvents = EventChannel('taskmind/native_teaching/events');
  final _packageController = TextEditingController();
  String? _error;
  bool _busy = false;
  NativeAndroidTeachingSession? _session;
  Timer? _pollTimer;
  StreamSubscription<dynamic>? _eventSubscription;
  int _nextSequence = 1;

  @override
  void initState() {
    super.initState();
    _eventSubscription = _nativeEvents.receiveBroadcastStream().listen(
      _onNativeEvent,
      onError: (Object error) {
        if (mounted)
          setState(() => _error = 'Android event capture error: $error');
      },
    );
  }

  @override
  void dispose() {
    _packageController.dispose();
    _pollTimer?.cancel();
    _eventSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startSession() async {
    final query = _packageController.text.trim();
    if (query.isEmpty) {
      setState(
        () => _error = 'Enter an installed app name or Android package name.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final package = await _nativeControl.invokeMethod<String>(
        'resolveAppPackage',
        {'query': query},
      );
      if (package == null || package.isEmpty) {
        throw PlatformException(
          code: 'app_not_found',
          message: 'Could not resolve that app name.',
        );
      }
      if (!mounted) return;
      final consent = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start native app teaching?'),
          content: Text(
            'TaskMind resolved "$query" to $package. It will capture clicks, text changes, scrolling, and screen changes in that app while this session is active. Password fields are excluded. Captured event details will be sent to your configured TaskMind backend.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Start session'),
            ),
          ],
        ),
      );
      if (consent != true || !mounted) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final enabled =
          await _nativeControl.invokeMethod<bool>('isAccessibilityEnabled') ??
          false;
      if (!enabled) {
        setState(() => _busy = false);
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enable TaskMind accessibility'),
            content: const Text(
              'Android requires you to enable TaskMind in Accessibility settings before it can observe the selected app. Capture runs only during a session and is filtered to the package entered here.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Later'),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _nativeControl.invokeMethod<void>(
                    'openAccessibilitySettings',
                  );
                },
                child: const Text('Open settings'),
              ),
            ],
          ),
        );
        return;
      }
      final session = await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .createSession(package: package, consentConfirmed: true);
      if (mounted)
        setState(() {
          _session = session;
          _busy = false;
        });
      await _startCapture();
    } on NativeAndroidTeachingApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    } on PlatformException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message ?? 'Could not find that app on this phone.';
          _busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Could not start session. Try again.';
          _busy = false;
        });
    }
  }

  Future<void> _startCapture() async {
    if (_session == null) return;
    setState(() => _busy = true);
    try {
      _nextSequence = 1;
      await _nativeControl.invokeMethod<void>('startCapture', {
        'package': _session!.packageName,
      });
      await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .startCapture(_session!.id);
      if (mounted)
        setState(() {
          _session = _session!.copyWith(
            status: NativeAndroidTeachingSessionStatus.recording,
          );
          _busy = false;
        });
      _startPolling();
    } on PlatformException catch (e) {
      await _nativeControl.invokeMethod<void>('stopCapture');
      if (mounted)
        setState(() {
          _error =
              e.message ?? 'Android could not launch the selected package.';
          _busy = false;
        });
    } on NativeAndroidTeachingApiException catch (e) {
      await _nativeControl.invokeMethod<void>('stopCapture');
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Could not start capture. Try again.';
          _busy = false;
        });
    }
  }

  Future<void> _onNativeEvent(dynamic raw) async {
    final session = _session;
    if (session == null ||
        session.status != NativeAndroidTeachingSessionStatus.recording ||
        raw is! Map)
      return;
    final event = Map<String, dynamic>.from(raw);
    event['sequence'] = _nextSequence++;
    try {
      await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .submitCapturedEvent(session.id, event);
      if (mounted)
        ref.invalidate(nativeAndroidTeachingEventsProvider(session.id));
    } catch (error) {
      if (mounted)
        setState(() => _error = 'Could not save a captured event: $error');
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted &&
          _session != null &&
          _session!.status == NativeAndroidTeachingSessionStatus.recording) {
        ref.invalidate(nativeAndroidTeachingSessionProvider(_session!.id));
      }
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
  }

  Future<void> _pause() async {
    if (_session == null) return;
    setState(() => _busy = true);
    try {
      await _nativeControl.invokeMethod<void>('pauseCapture');
      await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .pauseSession(_session!.id);
      if (mounted)
        setState(() {
          _session = _session!.copyWith(
            status: NativeAndroidTeachingSessionStatus.paused,
          );
          _busy = false;
        });
    } on NativeAndroidTeachingApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Could not pause. Try again.';
          _busy = false;
        });
    }
  }

  Future<void> _resume() async {
    if (_session == null) return;
    setState(() => _busy = true);
    try {
      await _nativeControl.invokeMethod<void>('resumeCapture');
      await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .resumeSession(_session!.id);
      if (mounted)
        setState(() {
          _session = _session!.copyWith(
            status: NativeAndroidTeachingSessionStatus.recording,
          );
          _busy = false;
        });
    } on NativeAndroidTeachingApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Could not resume. Try again.';
          _busy = false;
        });
    }
  }

  Future<void> _finish() async {
    if (_session == null) return;
    _stopPolling();
    setState(() => _busy = true);
    try {
      await _nativeControl.invokeMethod<void>('stopCapture');
      final finished = await ref
          .read(nativeAndroidTeachingRepositoryProvider)
          .finishSession(_session!.id);
      if (mounted)
        setState(() {
          _session = finished;
          _busy = false;
        });
    } on NativeAndroidTeachingApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Could not finish. Try again.';
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                      'Teach native Android app',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Type an installed app name such as Settings or Chrome, or enter its Android package name. TaskMind will ask you to enable its accessibility service, '
                      'then launch that app and capture clicks, text changes, scrolling, and screen changes only there. '
                      'Password fields are excluded.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Input section
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Target app',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _packageController,
                              decoration: InputDecoration(
                                labelText: 'App name or package name',
                                hintText:
                                    'Settings, Chrome, or com.android.chrome',
                                prefixIcon: const Icon(Icons.apps_rounded),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                              ),
                              onSubmitted: (_) => _startSession(),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                FilledButton.icon(
                                  onPressed: _busy ? null : _startSession,
                                  icon: _busy
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.play_circle_rounded),
                                  label: Text(
                                    _busy ? 'Starting...' : 'Start teaching',
                                  ),
                                ),
                              ],
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Active session
                    if (_session != null) ...[
                      _SessionPanel(
                        session: _session!,
                        onPause: _busy ? null : _pause,
                        onResume: _busy ? null : _resume,
                        onFinish: _busy ? null : _finish,
                        onCancel: _busy
                            ? null
                            : () => setState(() => _session = null),
                        onReview:
                            _session!.status ==
                                NativeAndroidTeachingSessionStatus.finished
                            ? () => _openDraftReview(_session!)
                            : null,
                        isBusy: _busy,
                      ),
                      const SizedBox(height: 24),

                      // Events list
                      _EventsList(sessionId: _session!.id),
                    ],

                    // History
                    const SizedBox(height: 28),
                    _HistorySection(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openDraftReview(NativeAndroidTeachingSession session) async {
    final learningSessionId = session
        .targetContext['workflow_learning_session_id']
        ?.toString();
    if (learningSessionId == null || learningSessionId.isEmpty) {
      setState(
        () => _error =
            'This session has no reviewable workflow. Record at least one event and finish again.',
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkflowDraftReviewScreen(sessionId: learningSessionId),
      ),
    );
  }
}

class _SessionPanel extends StatelessWidget {
  const _SessionPanel({
    required this.session,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onCancel,
    required this.onReview,
    required this.isBusy,
  });
  final NativeAndroidTeachingSession session;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onFinish;
  final VoidCallback? onCancel;
  final VoidCallback? onReview;
  final bool isBusy;

  Color _statusColor(BuildContext context) {
    switch (session.status) {
      case NativeAndroidTeachingSessionStatus.pending:
        return Theme.of(context).colorScheme.primary;
      case NativeAndroidTeachingSessionStatus.recording:
        return Colors.green;
      case NativeAndroidTeachingSessionStatus.paused:
        return Colors.orange;
      case NativeAndroidTeachingSessionStatus.finished:
        return Theme.of(context).colorScheme.primary;
      default:
        return Theme.of(context).hintColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _statusColor(context),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 100)
                      .clamp(140, 500)
                      .toDouble(),
                  child: Text(
                    'Session ${session.id} \u00B7 ${session.packageName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  session.status.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _statusColor(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (session.status ==
                    NativeAndroidTeachingSessionStatus.recording) ...[
                  OutlinedButton.icon(
                    onPressed: onPause,
                    icon: const Icon(Icons.pause_rounded),
                    label: const Text('Pause'),
                  ),
                  FilledButton.icon(
                    onPressed: onFinish,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Finish'),
                  ),
                ],
                if (session.status ==
                    NativeAndroidTeachingSessionStatus.paused) ...[
                  FilledButton.icon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Resume'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onFinish,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Finish'),
                  ),
                ],
                if (session.status ==
                    NativeAndroidTeachingSessionStatus.pending) ...[
                  TextButton(onPressed: onCancel, child: const Text('Cancel')),
                ],
                if (session.status ==
                        NativeAndroidTeachingSessionStatus.finished &&
                    onReview != null)
                  FilledButton.icon(
                    onPressed: onReview,
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Review workflow'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EventsList extends ConsumerWidget {
  const _EventsList({required this.sessionId});
  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(nativeAndroidTeachingEventsProvider(sessionId));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 150)
                      .clamp(120, 300)
                      .toDouble(),
                  child: Text(
                    'Captured events',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '(auto-refreshing)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            events.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Center(
                child: Text(
                  'Error: $error',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text('Interact with the app to capture events.'),
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length > 20 ? 20 : items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final e = items[index];
                    return _EventTile(event: e);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});
  final NativeAndroidTeachingEvent event;

  @override
  Widget build(BuildContext context) {
    final isSensitive = event.isSensitive;
    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 14,
        child: Text('${event.sequence}', style: const TextStyle(fontSize: 11)),
      ),
      title: Text(
        '${event.eventType.toUpperCase()} \u00B7 ${event.viewClass ?? 'Unknown'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isSensitive ? Theme.of(context).colorScheme.error : null,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${event.packageName} / ${event.activity ?? '?'} \u00B7 ${event.viewResourceId ?? ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (event.viewText != null && event.viewText!.isNotEmpty)
            Text(
              'Text: ${event.viewText}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).hintColor,
              ),
            ),
          if (event.inputText != null && event.inputText!.isNotEmpty)
            Text(
              'Input: ${event.inputText}',
              style: TextStyle(
                fontSize: 11,
                color: isSensitive
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
        ],
      ),
      trailing: Text(
        dateLabel(event.timestamp),
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

class _HistorySection extends ConsumerWidget {
  const _HistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(nativeAndroidTeachingListProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Session history',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        sessions.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Error: $error')),
          data: (items) {
            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No sessions yet')),
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final s = items[index];
                return ListTile(
                  leading: CircleAvatar(child: Text('${s.id}')),
                  title: Text(s.packageName),
                  subtitle: Text(
                    '${s.activity ?? ''} \u00B7 ${dateLabel(s.startedAt)}',
                  ),
                  trailing: Text(
                    s.status.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
