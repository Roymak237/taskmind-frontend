import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/workflow.dart';
import '../models/workflow_draft.dart';
import 'workflow_repository.dart';

class WorkflowLearningRepository {
  WorkflowLearningRepository(this._apiClient);

  final ApiClient _apiClient;
  Dio get _dio => _apiClient.dio;

  Future<WorkflowDraft> generate(String sessionId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/teaching-sessions/$sessionId/draft-workflow',
      );
      return WorkflowDraft.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<WorkflowDraft> update(String sessionId, WorkflowDraft draft) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/teaching-sessions/$sessionId/draft-workflow',
        data: draft.toUpdateJson(),
      );
      return WorkflowDraft.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Workflow> save(String sessionId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/teaching-sessions/$sessionId/draft-workflow/save',
      );
      return Workflow.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }
}
