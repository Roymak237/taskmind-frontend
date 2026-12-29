import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/workflow.dart';
import '../models/workflow_execution.dart';
import '../repositories/workflow_execution_repository.dart';
import '../repositories/workflow_learning_repository.dart';
import '../repositories/workflow_repository.dart';
import 'settings_providers.dart';

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(settingsProvider).backendApiKey),
);

final workflowRepositoryProvider = Provider<WorkflowRepository>(
  (ref) => WorkflowRepository(ref.watch(apiClientProvider)),
);

final workflowLearningRepositoryProvider = Provider<WorkflowLearningRepository>(
  (ref) => WorkflowLearningRepository(ref.watch(apiClientProvider)),
);

final workflowExecutionRepositoryProvider =
    Provider<WorkflowExecutionRepository>(
      (ref) => WorkflowExecutionRepository(ref.watch(apiClientProvider)),
    );

final workflowListProvider =
    FutureProvider.family<List<Workflow>, WorkflowFilter>(
      (ref, filter) => ref
          .watch(workflowRepositoryProvider)
          .list(search: filter.search, platform: filter.platform),
    );

final workflowDetailProvider = FutureProvider.family<Workflow, int>(
  (ref, id) => ref.watch(workflowRepositoryProvider).get(id),
);

final executionListProvider = FutureProvider<List<WorkflowExecutionSummary>>(
  (ref) => ref.watch(workflowExecutionRepositoryProvider).list(),
);

final executionDetailProvider = FutureProvider.family<WorkflowExecution, int>(
  (ref, id) => ref.watch(workflowExecutionRepositoryProvider).get(id),
);
