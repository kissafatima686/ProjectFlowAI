import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/user_story.dart';

export '../domain/user_story.dart';

class UserStoriesApiException implements Exception {
  const UserStoriesApiException(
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

class UserStoriesApi {
  UserStoriesApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<List<UserStory>> list(String projectId, String idToken) async {
    final response = await _request(
      'GET',
      _projectStoriesUri(projectId),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The user stories response is invalid.');
    }
    return payload
        .map((item) => UserStory.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<UserStoryDraft> generate(
    String projectId,
    UserStoryGenerateRequest input,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _childUri(projectId, 'generate'),
      idToken,
      body: input.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The AI user story response is invalid.');
    }
    return UserStoryDraft.fromJson(payload).copyWith(
      requirementId: input.requirementId,
    );
  }

  Future<UserStory> create(
    String projectId,
    UserStoryDraft story,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _projectStoriesUri(projectId),
      idToken,
      body: story.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The saved user story response is invalid.');
    }
    return UserStory.fromJson(payload);
  }

  Future<UserStory> update(
    String projectId,
    String storyId,
    UserStoryDraft changes,
    String idToken,
  ) async {
    final response = await _request(
      'PUT',
      _childUri(projectId, storyId),
      idToken,
      body: changes.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException(
        'The updated user story response is invalid.',
      );
    }
    return UserStory.fromJson(payload);
  }

  Future<void> delete(
    String projectId,
    String storyId,
    String idToken,
  ) async {
    final response = await _request(
      'DELETE',
      _childUri(projectId, storyId),
      idToken,
    );
    await _ensureSuccess(response);
  }

  void close() => _client.close();

  Uri _projectStoriesUri(String projectId) => Uri.parse(
    '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/user-stories',
  );

  Uri _childUri(String projectId, String child) {
    final baseUri = _projectStoriesUri(projectId);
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
      throw const UserStoriesApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  UserStoriesApiException _error(int statusCode, Object? payload) {
    var message = 'User stories request failed (HTTP $statusCode).';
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
    return UserStoriesApiException(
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
