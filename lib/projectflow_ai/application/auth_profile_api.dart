import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/auth_onboarding_profile.dart';

export '../domain/auth_onboarding_profile.dart';

class AuthProfileApiException implements Exception {
  const AuthProfileApiException(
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

class AuthProfileApi {
  AuthProfileApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<bool> hasCompletedOnboarding({required String idToken}) async {
    final request =
        http.Request('GET', Uri.parse('$_baseUrl/api/v1/auth/profile'))
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
          });
    final response = await _send(request);
    final responseBody = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseError(
        response.statusCode,
        responseBody,
        fallbackMessage: 'Could not load your workspace setup.',
      );
    }
    final payload = jsonDecode(responseBody);
    if (payload is! Map<String, dynamic> ||
        payload['onboarding_complete'] is! bool) {
      throw const AuthProfileApiException(
        'The ProjectFlow backend returned an invalid profile response.',
      );
    }
    return payload['onboarding_complete'] as bool;
  }

  Future<void> saveOnboarding({
    required String idToken,
    required AuthOnboardingProfile profile,
  }) async {
    final request =
        http.Request('PUT', Uri.parse('$_baseUrl/api/v1/auth/onboarding'))
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          });
    request.body = jsonEncode(profile.toJson());

    final response = await _send(request);
    final responseBody = await response.stream.bytesToString();
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    throw _responseError(
      response.statusCode,
      responseBody,
      fallbackMessage: 'Could not save your workspace setup.',
    );
  }

  Future<http.StreamedResponse> _send(http.Request request) async {
    try {
      return await _client.send(request);
    } on http.ClientException {
      throw const AuthProfileApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  AuthProfileApiException _responseError(
    int statusCode,
    String responseBody, {
    required String fallbackMessage,
  }) {
    var message = fallbackMessage;
    try {
      final payload = jsonDecode(responseBody);
      if (payload is Map<String, dynamic>) {
        final detail = payload['detail'];
        if (detail is String && detail.isNotEmpty) {
          message = detail;
        } else if (detail is List<Object?>) {
          final details = detail
              .whereType<Map<String, dynamic>>()
              .map((item) => item['msg'])
              .whereType<String>()
              .where((item) => item.isNotEmpty)
              .toList(growable: false);
          if (details.isNotEmpty) {
            message = details.join(' ');
          }
        }
      } else {
        message = 'The ProjectFlow backend returned an invalid response.';
      }
    } on FormatException {
      message = 'The ProjectFlow backend returned an invalid response.';
    }
    return AuthProfileApiException(
      message,
      statusCode: statusCode,
      requiresSignIn: statusCode == 401 || statusCode == 403,
    );
  }

  void close() => _client.close();
}
