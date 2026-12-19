import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/project_analytics.dart';

export '../domain/project_analytics.dart';

class AnalyticsApiException implements Exception {
  const AnalyticsApiException(
    this.message, {
    this.statusCode,
    this.requiresSignIn = false,
  });

  final String message;
  final int? statusCode;
  final bool requiresSignIn;

  @override
  String toString() => message;
}

class AnalyticsApi {
  AnalyticsApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<ProjectAnalytics> getProjectAnalytics(
    String projectId,
    String idToken,
  ) async {
    final request =
        http.Request(
            'GET',
            Uri.parse(
              '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/analytics',
            ),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
          });
    final response = await _send(request);
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseError(response.statusCode, body);
    }
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The analytics response is invalid.');
    }
    return ProjectAnalytics.fromJson(payload);
  }

  void close() => _client.close();

  Future<http.StreamedResponse> _send(http.Request request) async {
    try {
      return await _client.send(request);
    } on http.ClientException {
      throw const AnalyticsApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  AnalyticsApiException _responseError(int statusCode, String body) {
    var message = 'Could not load project analytics (HTTP $statusCode).';
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        final detail = payload['detail'];
        if (detail is String && detail.isNotEmpty) {
          message = detail;
        } else if (detail is List<Object?>) {
          final messages = detail
              .whereType<Map<String, dynamic>>()
              .map((item) => item['msg'])
              .whereType<String>()
              .where((item) => item.isNotEmpty)
              .toList(growable: false);
          if (messages.isNotEmpty) message = messages.join(' ');
        }
      } else {
        message = 'The ProjectFlow backend returned an invalid response.';
      }
    } on FormatException {
      message = 'The ProjectFlow backend returned an invalid response.';
    }
    return AnalyticsApiException(
      message,
      statusCode: statusCode,
      requiresSignIn: statusCode == 401 || statusCode == 403,
    );
  }
}
