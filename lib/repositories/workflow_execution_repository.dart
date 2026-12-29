import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/workflow_execution.dart';

class WorkflowExecutionRepository {
  WorkflowExecutionRepository(this._apiClient);

  final ApiClient _apiClient;
  Dio get _dio => _apiClient.dio;

  Future<WorkflowExecution> execute(
    int workflowId,
    Map<String, String> variables,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/executions/workflows/$workflowId',
        data: {'variables': variables},
      );
      return WorkflowExecution.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<WorkflowExecution> createDeviceExecution(
    int workflowId,
    Map<String, String> variables,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/executions/workflows/$workflowId/device',
        data: {'variables': variables},
      );
      return WorkflowExecution.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<void> reportDeviceStep(
    int executionId, {
    required int step,
    required String status,
    required String message,
    required int durationMs,
  }) async {
    try {
      await _dio.post<void>(
        '/api/v1/executions/$executionId/device-step',
        data: {
          'step': step,
          'status': status,
          'message': message,
          'duration_ms': durationMs,
        },
      );
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<void> finishDeviceExecution(
    int executionId, {
    required bool success,
    String? error,
  }) async {
    try {
      await _dio.post<void>(
        '/api/v1/executions/$executionId/device-finish',
        data: {'success': success, if (error != null) 'error_message': error},
      );
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<WorkflowExecution> get(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/executions/$id',
      );
      return WorkflowExecution.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<List<WorkflowExecutionSummary>> list({String search = ''}) async {
    try {
      final query = <String, dynamic>{};
      if (search.trim().isNotEmpty) query['search'] = search.trim();
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/executions',
        queryParameters: query,
      );
      return (response.data ?? const [])
          .map(
            (json) =>
                WorkflowExecutionSummary.fromJson(json as Map<String, dynamic>),
          )
          .toList(growable: false);
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }

  Future<WorkflowExecution> cancel(int id) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/executions/$id/cancel',
      );
      return WorkflowExecution.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowExecutionApiException.fromDio(error);
    }
  }
}

class WorkflowExecutionApiException implements Exception {
  const WorkflowExecutionApiException(this.message);
  final String message;

  factory WorkflowExecutionApiException.fromDio(DioException error) {
    final body = error.response?.data;
    final detail = body is Map<String, dynamic> ? body['detail'] : null;
    if (detail is String && detail.isNotEmpty)
      return WorkflowExecutionApiException(detail);
    if (error.response?.statusCode == 404) {
      return const WorkflowExecutionApiException(
        'This execution could not be found.',
      );
    }
    return const WorkflowExecutionApiException(
      'Could not reach the TaskMind backend. Check the connection and try again.',
    );
  }

  @override
  String toString() => message;
}
