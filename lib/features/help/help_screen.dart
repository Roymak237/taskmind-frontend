import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Guide'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TaskMind User Guide',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5),
            ),
            const SizedBox(height: 8),
            Text(
              'Everything you need to know to teach, manage, and run workflows.',
              style: TextStyle(fontSize: 16, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 32),

            _Section(
              title: '1. What TaskMind Does',
              body: 'TaskMind is a cross-platform workflow automation system. You teach it a task once by '
                  'performing the actions yourself (browser or native Android app), review the inferred steps, '
                  'save it as a workflow, then run it again automatically with your own variable values. '
                  'You can also type a natural-language command (e.g. "open Chrome and go to example.com") '
                  'and TaskMind will match it to a saved workflow and run it.',
            ),

            _Section(
              title: '2. Dashboard',
              body: 'The dashboard is your home. It shows quick actions to start teaching, view workflows, '
                  'execute, and check history. Top-right shows the backend connection status — tap it to '
                  're-check. Make sure the TaskMind backend (uvicorn on port 8000) is running before saving '
                  'or running anything.',
            ),

            _Section(
              title: '3. Teach (Browser)',
              body: 'Browser teaching records your actions on a website and turns them into a workflow:\n'
                  '1. Tap Teach, then give consent and enter the website URL.\n'
                  '2. Perform your task in the embedded browser (clicks, typing, navigation).\n'
                  '3. Finish the session — TaskMind infers the steps and creates a draft workflow.\n'
                  '4. Review the draft: mark which fields are variables (e.g. {{customer_name}}), '
                  'rename steps, set expected results.\n'
                  '5. Save the workflow.\n'
                  'Password fields are automatically excluded from capture.',
            ),

            _Section(
              title: '4. Teach (Native Android App)',
              body: 'Native Android teaching captures clicks, text changes, scrolling, and screen changes '
                  'inside an installed app using the Android AccessibilityService:\n'
                  '1. Tap Teach → Native Android Teaching.\n'
                  '2. Enter an app name (e.g. "Settings") or package name (e.g. com.android.chrome).\n'
                  '3. Enable TaskMind in Android Accessibility settings when prompted.\n'
                  '4. TaskMind launches the app; interact with it to capture events.\n'
                  '5. Pause, resume, or finish the session, then review the inferred workflow.\n'
                  'Only events from the target app are captured; other apps are ignored.',
            ),

            _Section(
              title: '5. Workflows',
              body: 'The Workflows section lists all your saved workflows. You can:\n'
                  '• Search and filter by platform (browser, windows, android).\n'
                  '• View each workflow\'s steps, variables, and last execution time.\n'
                  '• Edit a workflow to rename steps, change values, or update expected results.\n'
                  '• Delete workflows you no longer need.\n'
                  'A workflow has steps like: navigate, click, input, scroll. Each step can use variables '
                  'in {{variable_name}} syntax so you can fill in different values each run.',
            ),

            _Section(
              title: '6. Execute',
              body: 'Execute runs a saved workflow:\n'
                  '• Browser workflows run via Playwright (desktop browser automation).\n'
                  '• Windows workflows run via pywinauto (native Windows UI automation).\n'
                  '• Android workflows run via uiautomator2 on a connected Android device.\n'
                  'Enter values for any {{variables}} then tap Run. Each step is verified against its '
                  'expected result. If confidence drops below 0.5, execution pauses and asks for your action.',
            ),

            _Section(
              title: '7. Commands (Natural Language)',
              body: 'The Commands tab lets you type what you want done in plain English:\n'
                  '1. Type a command, e.g. "open Chrome and go to example.com" or "log in as Amina Yusuf".\n'
                  '2. Tap Interpret — TaskMind parses the intent (action, target, variables) and scores '
                  'confidence against your saved workflows.\n'
                  '3. Select the matching workflow from the list.\n'
                  '4. Tap "Run matched workflow" — TaskMind validates required variables and starts '
                  'execution on the appropriate platform.\n'
                  'Low confidence (< 0.5) means no clear match; try rephrasing or create the workflow first.',
            ),

            _Section(
              title: '8. History',
              body: 'History shows all past executions with status (completed, failed, cancelled), '
                  'started/completed times, and per-step results. Tap an execution to see detailed step '
                  'logs, including confidence scores, location methods, and verification results.',
            ),

            _Section(
              title: '9. Settings',
              body: 'Settings lets you configure the TaskMind backend URL and other app preferences. '
                  'Make sure the backend URL points to your running uvicorn server (default port 8000).',
            ),

            _Section(
              title: '10. Android Device Execution Requirements',
              body: 'To run Android workflows on a real device:\n'
                  '• Install uiautomator2 on the backend: pip install uiautomator2\n'
                  '• Connect an Android device via USB with ADB debugging enabled\n'
                  '• Verify with: adb devices (device should appear)\n'
                  '• Enable TaskMind AccessibilityService in Android Settings → Accessibility\n'
                  '• Set the workflow\'s target_context.device_id (or leave blank to auto-connect '
                  'the single connected device)\n'
                  'Without these, Android execution will report a clear error instead of running.',
            ),

            _Section(
              title: '11. Typical End-to-End Flow',
              body: '1. Start the backend (uvicorn app.main:app --port 8000).\n'
                  '2. Open TaskMind app; confirm "Backend connected" in the top-right.\n'
                  '3. Teach a task (browser or Android app).\n'
                  '4. Review and save the workflow with variables.\n'
                  '5. Run the workflow from Execute, or type a command in Commands.\n'
                  '6. Check History for results.\n',
            ),

            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: Colors.amber),
                        const SizedBox(width: 8),
                        const Text('Important', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'TaskMind captures your screen interactions. Password fields are always excluded. '
                      'Only teach apps and websites you trust, and review inferred workflows before saving.',
                      style: TextStyle(color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(body, style: TextStyle(fontSize: 14, height: 1.5, color: Theme.of(context).hintColor)),
        const SizedBox(height: 24),
      ],
    );
  }
}