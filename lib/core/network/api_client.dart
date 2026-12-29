import 'package:dio/dio.dart';
import '../config/api_config.dart';

class ApiClient {
  ApiClient([String apiKey = ''])
    : _dio = Dio(
        BaseOptions(
          baseUrl: ApiConfig.baseUrl,
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: {
            'Accept': 'application/json',
            if (apiKey.isNotEmpty) 'X-TaskMind-API-Key': apiKey,
          },
        ),
      );
  final Dio _dio;
  Dio get dio => _dio;
  Future<bool> checkHealth() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/health');
      return response.data?['status'] == 'ok' &&
          response.data?['database'] == 'connected';
    } on DioException {
      return false;
    }
  }
}
