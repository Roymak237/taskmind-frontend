import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/command.dart';

class CommandRepository {
  CommandRepository(this._apiClient);

  final ApiClient _apiClient;
  Dio get _dio => _apiClient.dio;

  Future<CommandInterpretResponse> interpret(String text) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/commands/interpret',
        data: {'text': text},
      );
      return CommandInterpretResponse.fromJson(response.data!);
    } on DioException catch (error) {
      throw CommandApiException.fromDio(error);
    }
  }

  Future<CommandInterpretResponse> prepareExecution(String text) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/commands/prepare-execution',
        data: {'text': text},
      );
      return CommandInterpretResponse.fromJson(response.data!);
    } on DioException catch (error) {
      throw CommandApiException.fromDio(error);
    }
  }
}

class CommandApiException implements Exception {
  const CommandApiException(this.message);
  final String message;

  factory CommandApiException.fromDio(DioException error) {
    final body = error.response?.data;
    final detail = body is Map<String, dynamic> ? body['detail'] : null;
    if (detail is String && detail.isNotEmpty) return CommandApiException(detail);
    if (detail is Map<String, dynamic>) {
      if (detail['message'] is String) return CommandApiException(detail['message'] as String);
      if (detail['missing_variables'] is List) {
        final missing = (detail['missing_variables'] as List).map((e) => e.toString()).join(', ');
        return CommandApiException('Missing required variables: $missing');
      }
    }
    if (detail is List) {
      final messages = detail
          .whereType<Map<String, dynamic>>()
          .map((item) => item['msg'])
          .whereType<String>()
          .toList();
      if (messages.isNotEmpty) return CommandApiException(messages.join('\n'));
    }
    if (error.response?.statusCode == 404) {
      return const CommandApiException('No matching workflow found for command.');
    }
    return const CommandApiException(
      'Could not reach the TaskMind backend. Check the connection and try again.',
    );
  }

  @override
  String toString() => message;
}