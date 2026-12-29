import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:taskmind/features/dashboard/dashboard_screen.dart';
import 'package:taskmind/features/workflows/workflow_library_screen.dart';
import 'package:taskmind/models/workflow.dart';
import 'package:taskmind/providers/workflow_providers.dart';
import 'package:taskmind/repositories/workflow_repository.dart';
import 'package:taskmind/core/network/api_client.dart';

void main() {
  testWidgets('user can create, edit, navigate to, and delete a workflow', (
    tester,
  ) async {
    final repository = _FakeWorkflowRepository();
    await tester.binding.setSurfaceSize(const Size(1024, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(repository, const DashboardScreen()));
    await tester.pumpAndSettle();
    if (find.byTooltip('Open navigation menu').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Workflows'));
    await tester.pumpAndSettle();
    expect(find.text('Workflow Library'), findsOneWidget);

    await tester.tap(find.text('Create workflow').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Register Vendor');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Adds a vendor record.',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Vendor Portal');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Add step'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Add Vendor');
    await tester.ensureVisible(find.text('Save workflow'));
    await tester.tap(find.text('Save workflow'));
    await tester.pumpAndSettle();

    expect(find.text('Register Vendor'), findsOneWidget);
    expect(repository.workflows, hasLength(1));

    await tester.tap(find.text('Register Vendor').last);
    await tester.pumpAndSettle();
    expect(find.text('Workflow details'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Register Supplier',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Register Supplier'), findsOneWidget);

    await tester.ensureVisible(find.text('Run workflow'));
    await tester.tap(find.text('Run workflow'));
    await tester.pumpAndSettle();
    expect(find.text('Execute workflows'), findsWidgets);
    expect(find.text('Register Supplier'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Register Supplier'), findsOneWidget);
    await tester.tap(find.text('Register Supplier').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete workflow'));
    await tester.pumpAndSettle();
    expect(find.text('Delete workflow?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(repository.workflows, isEmpty);
    expect(find.text('Your workflow library is empty'), findsOneWidget);
  });

  testWidgets('workflow library shows backend loading and error states', (
    tester,
  ) async {
    final completer = Completer<List<Workflow>>();
    final repository = _FakeWorkflowRepository(listFuture: completer.future);
    await tester.pumpWidget(_app(repository, const WorkflowLibraryScreen()));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.completeError(const WorkflowApiException('Backend unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load workflows'), findsOneWidget);
    expect(find.textContaining('Backend unavailable'), findsOneWidget);
  });

  testWidgets('dashboard opens workflow library on a phone-sized layout', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(_FakeWorkflowRepository(), const DashboardScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workflows'));
    await tester.pumpAndSettle();

    expect(find.text('Workflow Library'), findsOneWidget);
  });
}

Widget _app(WorkflowRepository repository, Widget home) => ProviderScope(
  overrides: [
    workflowRepositoryProvider.overrideWithValue(repository),
    apiClientProvider.overrideWithValue(_FakeApiClient()),
  ],
  child: MaterialApp(home: Scaffold(body: home)),
);

class _FakeApiClient extends ApiClient {
  @override
  Future<bool> checkHealth() async => true;
}

class _FakeWorkflowRepository extends WorkflowRepository {
  _FakeWorkflowRepository({this.listFuture}) : super(ApiClient());

  final Future<List<Workflow>>? listFuture;
  final List<Workflow> workflows = [];
  int _nextId = 1;

  @override
  Future<List<Workflow>> list({
    String search = '',
    WorkflowPlatform? platform,
  }) async {
    final pending = listFuture;
    if (pending != null) return pending;
    return workflows.where((workflow) {
      final matchesSearch = workflow.name.toLowerCase().contains(
        search.toLowerCase(),
      );
      final matchesPlatform = platform == null || workflow.platform == platform;
      return matchesSearch && matchesPlatform;
    }).toList();
  }

  @override
  Future<Workflow> get(int id) async =>
      workflows.firstWhere((workflow) => workflow.id == id);

  @override
  Future<Workflow> create(Map<String, dynamic> payload) async {
    final now = DateTime.now();
    final workflow = _fromPayload(_nextId++, payload, now, now);
    workflows.add(workflow);
    return workflow;
  }

  @override
  Future<Workflow> update(int id, Map<String, dynamic> payload) async {
    final index = workflows.indexWhere((workflow) => workflow.id == id);
    final existing = workflows[index];
    final updated = _fromPayload(
      id,
      {
        'name': existing.name,
        'description': existing.description,
        'platform': existing.platform.value,
        'application_name': existing.applicationName,
        'status': existing.status,
        'steps': [for (final step in existing.steps) step.toJson()],
        ...payload,
      },
      existing.createdAt,
      DateTime.now(),
    );
    workflows[index] = updated;
    return updated;
  }

  @override
  Future<void> delete(int id) async =>
      workflows.removeWhere((workflow) => workflow.id == id);

  Workflow _fromPayload(
    int id,
    Map<String, dynamic> payload,
    DateTime created,
    DateTime updated,
  ) => Workflow(
    id: id,
    name: payload['name'] as String,
    description: payload['description'] as String?,
    platform: WorkflowPlatform.fromValue(payload['platform'] as String),
    applicationName: payload['application_name'] as String,
    status: payload['status'] as String,
    steps: (payload['steps'] as List<dynamic>)
        .map((step) => WorkflowStep.fromJson(step as Map<String, dynamic>))
        .toList(),
    createdAt: created,
    updatedAt: updated,
  );
}
