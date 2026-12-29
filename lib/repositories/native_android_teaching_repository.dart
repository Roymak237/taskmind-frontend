import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/native_android_teaching.dart';

class NativeAndroidTeachingRepository {
  NativeAndroidTeachingRepository(this._apiClient);

  final ApiClient _apiClient;
  Dio get _dio => _apiClient.dio;

  Future<NativeAndroidTeachingSession> createSession({
    required String package,
    required bool consentConfirmed,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/native-android-teaching/sessions',
        data: {
          'package': package,
          'consent_confirmed': consentConfirmed,
        },
      );
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<NativeAndroidTeachingSession> startCapture(int sessionId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/native-android-teaching/sessions/$sessionId/start',
      );
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<NativeAndroidTeachingSession> getSession(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/api/v1/native-android-teaching/sessions/$id');
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<List<NativeAndroidTeachingSessionSummary>> listSessions({String search = ''}) async {
    try {
      final query = <String, dynamic>{};
      if (search.trim().isNotEmpty) query['search'] = search.trim();
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/native-android-teaching/sessions',
        queryParameters: query,
      );
      return (response.data ?? const [])
          .map((json) => NativeAndroidTeachingSessionSummary.fromJson(json as Map<String, dynamic>))
          .toList(growable: false);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<NativeAndroidTeachingSession> pauseSession(int id) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>('/api/v1/native-android-teaching/sessions/$id/pause');
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<NativeAndroidTeachingSession> resumeSession(int id) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>('/api/v1/native-android-teaching/sessions/$id/resume');
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<NativeAndroidTeachingSession> finishSession(int id) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>('/api/v1/native-android-teaching/sessions/$id/finish');
      return NativeAndroidTeachingSession.fromJson(response.data!);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<List<NativeAndroidTeachingEvent>> getEvents(int sessionId) async {
    try {
      final response = await _dio.get<List<dynamic>>('/api/v1/native-android-teaching/sessions/$sessionId/events');
      return (response.data ?? const [])
          .map((json) => NativeAndroidTeachingEvent.fromJson(json as Map<String, dynamic>))
          .toList(growable: false);
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }

  Future<void> submitCapturedEvent(int sessionId, Map<String, dynamic> event) async {
    try {
      await _dio.post<void>(
        '/api/v1/native-android-teaching/sessions/$sessionId/events',
        data: [event],
      );
    } on DioException catch (error) {
      throw NativeAndroidTeachingApiException.fromDio(error);
    }
  }
}

class NativeAndroidTeachingApiException implements Exception {
  const NativeAndroidTeachingApiException(this.message);
  final String message;

  factory NativeAndroidTeachingApiException.fromDio(DioException error) {
    final body = error.response?.data;
    final detail = body is Map<String, dynamic> ? body['detail'] : null;
    if (detail is String && detail.isNotEmpty) return NativeAndroidTeachingApiException(detail);
    if (error.response?.statusCode == 404) {
      return const NativeAndroidTeachingApiException('This session could not be found.');
    }
    return const NativeAndroidTeachingApiException(
      'Could not reach the TaskMind backend. Check the connection and try again.',
    );
  }

  @override
  String toString() => message;
}
