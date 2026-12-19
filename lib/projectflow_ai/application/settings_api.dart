import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/user_settings.dart';

export '../domain/user_settings.dart';

class SettingsApiException implements Exception {
  const SettingsApiException(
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

class SettingsApi {
  SettingsApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<UserSettings> getSettings(String idToken) async {
    final response = await _request(
      'GET',
      Uri.parse('$_baseUrl/api/v1/settings'),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The settings response is invalid.');
    }
    return UserSettings.fromJson(payload);
  }

  Future<UserSettings> updateSettings(
    UserSettings settings,
    String idToken,
  ) async {
    final response = await _request(
      'PUT',
      Uri.parse('$_baseUrl/api/v1/settings'),
      idToken,
      body: settings.toUpdateJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The saved settings response is invalid.');
    }
    return UserSettings.fromJson(payload);
  }

  Future<List<AppNotification>> listNotifications(String idToken) async {
    final response = await _request(
      'GET',
      Uri.parse('$_baseUrl/api/v1/notifications'),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The notifications response is invalid.');
    }
    return payload
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> markNotificationRead(
    String notificationId,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      Uri.parse(
        '$_baseUrl/api/v1/notifications/${Uri.encodeComponent(notificationId)}/read',
      ),
      idToken,
    );
    await _ensureSuccess(response);
  }

  Future<void> markAllNotificationsRead(String idToken) async {
    final response = await _request(
      'POST',
      Uri.parse('$_baseUrl/api/v1/notifications/read-all'),
      idToken,
    );
    await _ensureSuccess(response);
  }

  void close() => _client.close();

  Future<http.StreamedResponse> _request(
    String method,
    Uri uri,
    String idToken, {
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $idToken',
      });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    try {
      return await _client.send(request);
    } on http.ClientException {
      throw const SettingsApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  SettingsApiException _error(int statusCode, Object? payload) {
    var message = 'Settings request failed (HTTP $statusCode).';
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
    }
    return SettingsApiException(
      message,
      statusCode: statusCode,
      requiresSignIn: statusCode == 401 || statusCode == 403,
    );
  }

  Future<void> _ensureSuccess(http.StreamedResponse response) async {
    final body = await response.stream.bytesToString();
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    Object? payload;
    try {
      payload = jsonDecode(body);
    } on FormatException {
      payload = null;
    }
    throw _error(response.statusCode, payload);
  }

  Future<Object?> _decodeResponse(http.StreamedResponse response) async {
    final body = await response.stream.bytesToString();
    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
    Object? payload;
    try {
      payload = jsonDecode(body);
    } on FormatException {
      if (!isSuccess) {
        throw _error(response.statusCode, null);
      }
      rethrow;
    }
    if (!isSuccess) {
      throw _error(response.statusCode, payload);
    }
    return payload;
  }
}
