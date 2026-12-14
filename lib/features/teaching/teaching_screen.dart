import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/network/api_client.dart';
import '../../models/workflow.dart';
import '../../providers/workflow_providers.dart';
import 'workflow_draft_review_screen.dart';

class TeachingScreen extends ConsumerStatefulWidget {
  const TeachingScreen({super.key});
  @override
  ConsumerState<TeachingScreen> createState() => _TeachingScreenState();
}

class _TeachingScreenState extends ConsumerState<TeachingScreen> {
  Map<String, dynamic>? _session;
  ApiClient? _apiClient;
  bool _busy = false;
  String? _error;
  String _targetUrl = 'https://example.com';
  WebViewController? _webViewController;
  bool _observerStarted = false;
  bool _desktopObserver = false;
  String? _pageError;
  int _pageProgress = 0;
  final List<Map<String, dynamic>> _capturedEvents = [];
  Timer? _eventPollTimer;
  Future<void> _pendingEventWrite = Future<void>.value();

  Future<void> _request(String path, {Map<String, dynamic>? data}) async {
    if (!mounted) return;
    setState(() { _busy = true; _error = null; });
    try {
      final client = ref.read(apiClientProvider);
      _apiClient = client;
      final response = await client.dio.post<Map<String, dynamic>>(path, data: data);
      if (mounted) {
        setState(() {
          _session = response.data;
          final events = response.data?['events'] as List<dynamic>?;
          if (events != null) {
            _capturedEvents
              ..clear()
              ..addAll(events.cast<Map<String, dynamic>>());
          }
        });
      }
    } catch (e) { if (mounted) setState(() => _error = 'Request failed: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _start() async {
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    final consent = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Before teaching'),
      content: Text('TaskMind will store browser interaction events you perform, including accessible target names and non-sensitive input. ${isWindows ? 'A separate visible browser window will open.' : 'The website will open inside TaskMind.'} Recognized password, credential, and payment fields are redacted. Avoid entering sensitive information and teach only non-sensitive tasks.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('I consent')),
      ],
    ));
    if (consent == true) {
      final platform = defaultTargetPlatform == TargetPlatform.windows ? 'windows' : 'android';
      await _request('/api/v1/teaching-sessions', data: {'platform': platform, 'target_context': {}, 'consent_confirmed': true});
      if (_session != null) {
        if (mounted) {
          setState(() {
            _capturedEvents.clear();
            _observerStarted = false;
            _desktopObserver = false;
          });
        }
        await _showTargetUrlDialog();
      }
    }
  }

  Future<void> _showTargetUrlDialog() async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => _TargetUrlDialog(initialUrl: _targetUrl),
    );
    if (url != null && mounted) {
      _targetUrl = url;
      await _startObserver(url);
    }
  }

  Future<void> _startObserver(String url) async {
    final uri = _normalizeWebsiteUrl(url);
    if (uri == null) {
      setState(() => _error = 'Enter a valid website URL starting with http:// or https://.');
      return;
    }
    final targetUrl = uri.toString();
    setState(() { _busy = true; _error = null; _pageError = null; _pageProgress = 0; });
    try {
      final isWindows = _session?['platform'] == 'windows';
      final action = isWindows ? 'start-observer' : 'target';
      await ref.read(apiClientProvider).dio.post(
        '/api/v1/teaching-sessions/${_session!['id']}/$action',
        data: {'target_url': targetUrl},
      );
      if (!isWindows) await _initializeWebView(targetUrl);
      if (mounted) setState(() { _targetUrl = targetUrl; _observerStarted = true; _desktopObserver = isWindows; });
      _startEventPolling();
      debugPrint('[TaskMind] Observer started for $targetUrl, session=${_session!['id']}');
    } catch (e) { if (mounted) setState(() => _error = 'Failed to start browser observer: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _initializeWebView(String url) async {
    final controller = WebViewController();
    _webViewController = controller;
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(const Color(0x00000000));
    await controller.addJavaScriptChannel(
      'TaskMindObserver',
      onMessageReceived: (JavaScriptMessage message) {
        _handleCapturedEvent(message.message);
      },
    );
    await controller.setNavigationDelegate(NavigationDelegate(
      onPageStarted: (_) {
        if (mounted) setState(() { _pageError = null; _pageProgress = 0; });
      },
      onProgress: (progress) {
        if (mounted) setState(() => _pageProgress = progress);
      },
      onPageFinished: (String _) {
        if (mounted) setState(() => _pageProgress = 100);
        _injectCaptureScript();
        debugPrint('[TaskMind] Page finished, capture script injected');
      },
      onWebResourceError: (WebResourceError error) {
        if (error.isForMainFrame == true && mounted) {
          setState(() => _pageError = error.description);
        }
      },
      onNavigationRequest: (_) => NavigationDecision.navigate,
    ));
    await controller.loadRequest(Uri.parse(url));
  }

  Future<void> _retryPage() async {
    final controller = _webViewController;
    if (controller == null) return;
    setState(() { _pageError = null; _pageProgress = 0; });
    await controller.reload();
  }

  void _injectCaptureScript() {
    const script = '''
    (() => {
      if (window.__taskmind_injected) return;
      window.__taskmind_injected = true;
      window.__taskmind_events = [];
      window.__taskmind_capture = true;

      function getSelector(element) {
        const label = element.getAttribute('aria-label') ||
                      element.getAttribute('aria-labelledby') ||
                      (element.tagName === 'INPUT' && element.labels?.[0]?.textContent) ||
                      element.getAttribute('title') ||
                      element.textContent?.trim().slice(0, 50) ||
                      element.tagName.toLowerCase();

        const role = element.getAttribute('role') ||
                     (element.tagName === 'A' ? 'link' :
                      element.tagName === 'BUTTON' ? 'button' :
                      element.tagName === 'INPUT' ? 'textbox' :
                      element.tagName === 'SELECT' ? 'combobox' :
                      element.tagName === 'TEXTAREA' ? 'textbox' : null);

        return { label, role };
      }

      function createEventId() {
        if (window.crypto && typeof window.crypto.randomUUID === 'function') {
          return window.crypto.randomUUID();
        }
        return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (char) => {
          const random = Math.floor(Math.random() * 16);
          return (char === 'x' ? random : (random & 0x3) | 0x8).toString(16);
        });
      }

      function captureEvent(type, element, extra = {}) {
        if (!window.__taskmind_capture) return;

        const { label, role } = getSelector(element);
        const event = {
          event_id: createEventId(),
          sequence: window.__taskmind_events.length + 1,
          timestamp: new Date().toISOString(),
          event_type: type,
          application_context: {
            platform: 'android',
            name: document.title || 'Unknown',
            page_url: window.location.href,
          },
          target: { role, name: label },
          input: { kind: 'none', value: null },
          capture_capabilities: ['accessible_name'],
          ...extra,
        };
        window.__taskmind_events.push(event);

        if (window.TaskMindObserver && typeof window.TaskMindObserver.postMessage === 'function') {
          window.TaskMindObserver.postMessage(JSON.stringify(event));
        }
      }

      document.addEventListener('click', (e) => {
        captureEvent('click', e.target);
      }, true);

      document.addEventListener('change', (e) => {
        const target = e.target;
        if (target.tagName === 'INPUT' || target.tagName === 'TEXTAREA' || target.tagName === 'SELECT') {
          const sensitive = target.type === 'password' ||
            /password|secret|token|credit.?card|card|cc-|cvv|cvc|ssn/i.test(
              [target.name, target.id, target.autocomplete].join(' '));
          captureEvent('input', target, {
            input: {
              kind: sensitive ? 'password' : 'text',
              value: sensitive ? null : target.value,
              redacted: sensitive,
            },
          });
        }
      }, true);

      let lastUrl = window.location.href;
      const originalPushState = history.pushState;
      const originalReplaceState = history.replaceState;
      history.pushState = function(...args) {
        originalPushState.apply(this, args);
        setTimeout(() => {
          if (window.location.href !== lastUrl) {
            captureEvent('navigation', document.body, {
              application_context: {
                platform: 'android',
                name: document.title || 'Unknown',
                page_url: window.location.href,
              },
            });
            lastUrl = window.location.href;
          }
        }, 0);
      };
      history.replaceState = function(...args) {
        originalReplaceState.apply(this, args);
        setTimeout(() => {
          if (window.location.href !== lastUrl) {
            captureEvent('navigation', document.body, {
              application_context: {
                platform: 'android',
                name: document.title || 'Unknown',
                page_url: window.location.href,
              },
            });
            lastUrl = window.location.href;
          }
        }, 0);
      };
      window.addEventListener('popstate', () => {
        if (window.location.href !== lastUrl) {
          captureEvent('navigation', document.body, {
            application_context: {
              platform: 'android',
              name: document.title || 'Unknown',
              page_url: window.location.href,
            },
          });
          lastUrl = window.location.href;
        }
      });

      let scrollTimeout;
      window.addEventListener('scroll', () => {
        clearTimeout(scrollTimeout);
        scrollTimeout = setTimeout(() => {
          captureEvent('scroll', document.body);
        }, 150);
      }, { passive: true });

      console.log('TaskMind observer injected successfully');
    })();
    ''';
    _webViewController?.runJavaScript(script);
    debugPrint('[TaskMind] Capture JS script executed');
  }

  void _handleCapturedEvent(String message) {
    if (!mounted || _session?['status'] != 'recording') return;
    debugPrint('[TaskMind] JS channel message received: ${message.length} chars');
    try {
      final event = jsonDecode(message) as Map<String, dynamic>;
      setState(() {
        _capturedEvents.add(event);
      });
      _pendingEventWrite = _pendingEventWrite.then((_) => _sendEventToBackend(event));
    } catch (e) {
      debugPrint('Failed to parse captured event: $e');
    }
  }

  Future<void> _sendEventToBackend(Map<String, dynamic> event) async {
    final sessionId = _session?['id'];
    final client = _apiClient;
    if (sessionId == null || client == null) return;
    try {
      await client.dio.post(
        '/api/v1/teaching-sessions/$sessionId/events',
        data: event,
      );
      debugPrint('[TaskMind] Event sent to backend: ${event['event_type']}');
    } catch (e) {
      debugPrint('Failed to send event: $e');
      if (mounted) setState(() => _error = 'An event could not be saved. Check the backend connection and retry the page.');
    }
  }

  void _startEventPolling() {
    _eventPollTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!_observerStarted || _session == null) {
        timer.cancel();
        return;
      }
      _pollEventsFromBackend();
    });
  }

  Future<void> _pollEventsFromBackend() async {
    final client = _apiClient;
    final sessionId = _session?['id'];
    if (client == null || sessionId == null) return;
    try {
      final response = await client.dio.get<Map<String, dynamic>>(
        '/api/v1/teaching-sessions/$sessionId',
      );
      final events = (response.data?['events'] as List<dynamic>?) ?? [];
      if (!mounted) return;
      setState(() {
        _capturedEvents.clear();
        _capturedEvents.addAll(events.cast<Map<String, dynamic>>());
      });
    } catch (e) {
      debugPrint('Failed to poll events: $e');
    }
  }

  Future<void> _pause() async {
    await _webViewController?.runJavaScript('window.__taskmind_capture = false;');
    await _pendingEventWrite;
    await _request('/api/v1/teaching-sessions/${_session!['id']}/pause');
    if (_session?['status'] == 'recording') {
      await _webViewController?.runJavaScript('window.__taskmind_capture = true;');
    }
  }

  Future<void> _resume() async {
    await _request('/api/v1/teaching-sessions/${_session!['id']}/resume');
    if (_session?['status'] == 'recording') {
      await _webViewController?.runJavaScript('window.__taskmind_capture = true;');
    }
  }

  Future<void> _finish() async {
    _eventPollTimer?.cancel();
    await _webViewController?.runJavaScript('window.__taskmind_capture = false;');
    await _pendingEventWrite;
    await _request('/api/v1/teaching-sessions/${_session!['id']}/finish');
    if (_session?['status'] == 'finished' && mounted) {
      setState(() => _observerStarted = false);
    }
  }

  Future<void> _reviewWorkflowDraft() async {
    final sessionId = _session?['id'] as String?;
    if (sessionId == null) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => WorkflowDraftReviewScreen(sessionId: sessionId),
    ));
    if (saved == true && mounted) {
      ref.invalidate(workflowListProvider(const WorkflowFilter()));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reviewed workflow saved. It is not executable yet.')));
    }
  }

  Future<void> _finishQuietly(Future<void> Function() sendFinish) async {
    try {
      await _pendingEventWrite;
      await sendFinish();
    } catch (error) {
      debugPrint('Could not finish teaching session during navigation: $error');
    }
  }

  @override
  void dispose() {
    _eventPollTimer?.cancel();
    final sessionId = _session?['id'] as String?;
    final client = _apiClient;
    if (sessionId != null && client != null && _session?['status'] != 'finished') {
      // The WebView is being torn down with this screen. Calling its platform
      // controller during element deactivation can race native view disposal.
      // Finish the session on the backend; WebView disposal stops page capture.
      unawaited(_finishQuietly(
        () async => await client.dio.post<void>('/api/v1/teaching-sessions/$sessionId/finish'),
      ));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final status = session?['status'] as String?;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Teach a browser workflow', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Enter a URL and perform the task in the TaskMind browser. Windows opens a separate visible browser window; Android uses the embedded browser. Supported interactions are stored in this session.'),
        const SizedBox(height: 18),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Session status: ${status ?? 'not started'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                Wrap(spacing: 10, runSpacing: 8, children: [
                  if (session == null || status == 'finished')
                    FilledButton.icon(
                      onPressed: _busy ? null : _start,
                      icon: const Icon(Icons.fiber_manual_record),
                      label: Text(status == 'finished' ? 'Teach another workflow' : 'Start teaching'),
                    ),
                  if (status == 'recording' && !_observerStarted) ...[
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _showTargetUrlDialog(),
                      icon: const Icon(Icons.web),
                      label: const Text('Launch browser observer'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : _pause,
                      child: const Text('Pause'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : _finish,
                      child: const Text('Finish'),
                    ),
                  ],
                  if (status == 'recording' && _observerStarted) ...[
                    OutlinedButton(
                      onPressed: _busy ? null : _pause,
                      child: const Text('Pause recording'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : _finish,
                      child: const Text('Finish teaching'),
                    ),
                  ],
                  if (status == 'paused') ...[
                    FilledButton(
                      onPressed: _busy ? null : _resume,
                      child: const Text('Resume'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : _finish,
                      child: const Text('Finish'),
                    ),
                  ],
                  if (status == 'finished' && _capturedEvents.isNotEmpty)
                    FilledButton.icon(
                      onPressed: _busy ? null : _reviewWorkflowDraft,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('Review inferred workflow'),
                    ),
                ]),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              ],
            ),
          ),
        ),

        if (_observerStarted && _desktopObserver) ...[
          const SizedBox(height: 18),
          Card(child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Icon(Icons.open_in_browser, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              const Expanded(child: Text('A visible Playwright browser window is open. Perform the task there; captured events will appear below.')),
            ]),
          )),
        ],

        if (_observerStarted && !_desktopObserver && _webViewController != null) ...[
          const SizedBox(height: 18),
          Text('Browser Observer', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SizedBox(
            height: 500,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  WebViewWidget(controller: _webViewController!),
                  if (_pageProgress < 100 && _pageError == null)
                    Align(
                      alignment: Alignment.topCenter,
                      child: LinearProgressIndicator(value: _pageProgress == 0 ? null : _pageProgress / 100),
                    ),
                  if (_pageError != null)
                    ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: Center(child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.public_off_rounded, size: 42, color: Theme.of(context).colorScheme.primary),
                            const SizedBox(height: 12),
                            Text('This page could not be opened', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            const Text('Check the URL and connection, then retry. Some websites block embedded browsers.', textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            Text(_pageError!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor), textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton.icon(onPressed: _retryPage, icon: const Icon(Icons.refresh_rounded), label: const Text('Retry')),
                          ]),
                        ),
                      )),
                    ),
                ],
              ),
            ),
          ),
        ],

        if (session != null) ...[
          const SizedBox(height: 18),
          Text('Captured events (${_capturedEvents.length})', style: Theme.of(context).textTheme.titleLarge),
          if (_capturedEvents.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 12), child: Text('No events captured yet. Interact with the browser above.'))
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _capturedEvents.length,
              itemBuilder: (context, index) {
                final item = _capturedEvents[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${item['sequence'] ?? index + 1}')),
                    title: Text('${item['event_type'] ?? 'unknown'} · ${item['target']?['name'] ?? 'Unlabeled target'}'),
                    subtitle: Text('${item['application_context']?['name'] ?? 'Unknown app'} · ${item['timestamp'] ?? ''}'),
                  ),
                );
              },
            ),
        ],
      ],
    );
  }
}

class _TargetUrlDialog extends StatefulWidget {
  const _TargetUrlDialog({required this.initialUrl});

  final String initialUrl;

  @override
  State<_TargetUrlDialog> createState() => _TargetUrlDialogState();
}

class _TargetUrlDialogState extends State<_TargetUrlDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialUrl);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Enter URL to teach'),
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Target URL',
              hintText: 'https://example.com',
            ),
            validator: (value) => _normalizeWebsiteUrl(value ?? '') == null
                ? 'Enter a valid website URL'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState?.validate() == true) {
                Navigator.pop(
                  context,
                  _normalizeWebsiteUrl(_controller.text)!.toString(),
                );
              }
            },
            child: const Text('Start Observer'),
          ),
        ],
      );
}

Uri? _normalizeWebsiteUrl(String rawUrl) {
  var value = rawUrl.trim();
  if (value.isEmpty) return null;

  final explicitScheme = RegExp(
    r'^([a-z][a-z0-9+.-]*):\/\/',
    caseSensitive: false,
  ).firstMatch(value);
  if (explicitScheme == null) {
    value = 'https://$value';
  } else {
    final scheme = explicitScheme.group(1)!.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
  }

  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return uri;
}
