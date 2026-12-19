import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/project_sprint.dart';

export '../domain/project_sprint.dart';

class SprintsApiException implements Exception {
  const SprintsApiException(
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

class SprintsApi {
  SprintsApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<List<ProjectSprint>> list(String projectId, String idToken) async {
    final response = await _request(
      'GET',
      _projectSprintsUri(projectId),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The sprints response is invalid.');
    }
    return payload
        .map((item) => ProjectSprint.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<ProjectSprint> create(
    String projectId,
    SprintDraft sprint,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _projectSprintsUri(projectId),
      idToken,
      body: sprint.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The saved sprint response is invalid.');
    }
    return ProjectSprint.fromJson(payload);
  }

  Future<ProjectSprint> update(
    String projectId,
    String sprintId,
    SprintDraft changes,
    String idToken,
  ) async {
    final response = await _request(
      'PUT',
      _childUri(projectId, sprintId),
      idToken,
      body: changes.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The updated sprint response is invalid.');
    }
    return ProjectSprint.fromJson(payload);
  }

  Future<ProjectSprint> updateStatus(
    String projectId,
    String sprintId,
    String status,
    String idToken,
  ) async {
    final baseUri = _childUri(projectId, sprintId);
    final uri = baseUri.replace(
      pathSegments: [...baseUri.pathSegments, 'status'],
    );
    final response = await _request(
      'PATCH',
      uri,
      idToken,
      body: {'status': status},
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The updated sprint response is invalid.');
    }
    return ProjectSprint.fromJson(payload);
  }

  Future<void> delete(
    String projectId,
    String sprintId,
    String idToken,
  ) async {
    final response = await _request(
      'DELETE',
      _childUri(projectId, sprintId),
      idToken,
    );
    await _ensureSuccess(response);
  }

  void close() => _client.close();

  Uri _projectSprintsUri(String projectId) => Uri.parse(
    '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/sprints',
  );

  Uri _childUri(String projectId, String child) {
    final baseUri = _projectSprintsUri(projectId);
    return baseUri.replace(pathSegments: [...baseUri.pathSegments, child]);
  }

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
      throw const SprintsApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  SprintsApiException _error(int statusCode, Object? payload) {
    var message = 'Sprints request failed (HTTP $statusCode).';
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
    return SprintsApiException(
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
