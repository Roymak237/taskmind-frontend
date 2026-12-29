import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/workflow.dart';

class WorkflowRepository {
  WorkflowRepository(this._apiClient);

  final ApiClient _apiClient;
  Dio get _dio => _apiClient.dio;

  Future<List<Workflow>> list({
    String search = '',
    WorkflowPlatform? platform,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/workflows',
        queryParameters: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (platform != null) 'platform': platform.value,
        },
      );
      return (response.data ?? const [])
          .map((json) => Workflow.fromJson(json as Map<String, dynamic>))
          .toList(growable: false);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Workflow> get(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/workflows/$id');
      return Workflow.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Workflow> create(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/workflows',
        data: payload,
      );
      return Workflow.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Workflow> update(int id, Map<String, dynamic> payload) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/workflows/$id',
        data: payload,
      );
      return Workflow.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<void> delete(int id) async {
    try {
      await _dio.delete<void>('/workflows/$id');
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Map<String, dynamic>> exportWorkflow(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/workflows/$id/export',
      );
      return response.data!;
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }

  Future<Workflow> importWorkflow(Map<String, dynamic> document) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/workflows/import',
        data: document,
      );
      return Workflow.fromJson(response.data!);
    } on DioException catch (error) {
      throw WorkflowApiException.fromDio(error);
    }
  }
}

class WorkflowApiException implements Exception {
  const WorkflowApiException(this.message);
  final String message;

  factory WorkflowApiException.fromDio(DioException error) {
    final body = error.response?.data;
    final detail = body is Map<String, dynamic> ? body['detail'] : null;
    if (detail is String && detail.isNotEmpty)
      return WorkflowApiException(detail);
    if (detail is List) {
      final messages = detail
          .whereType<Map<String, dynamic>>()
          .map((item) => item['msg'])
          .whereType<String>()
          .toList();
      if (messages.isNotEmpty) return WorkflowApiException(messages.join('\n'));
    }
    if (error.response?.statusCode == 404) {
      return const WorkflowApiException('This workflow could not be found.');
    }
    return const WorkflowApiException(
      'Could not reach the TaskMind backend. Check the connection and try again.',
    );
  }

  @override
  String toString() => message;
}
