import 'dart:convert';

import 'package:http/http.dart' as http;

import 'project_store_api.dart';
import '../domain/project_requirement.dart';

class RequirementsApi {
  RequirementsApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<List<ProjectRequirement>> list(
    String projectId,
    String idToken,
  ) async {
    final response = await _request(
      'GET',
      _projectRequirementsUri(projectId),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The requirements response is invalid.');
    }
    return payload
        .map(
          (item) => ProjectRequirement.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<List<RequirementDraft>> generateDrafts(
    String projectId,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _childUri(projectId, 'generate'),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic> ||
        payload['requirements'] is! List<Object?>) {
      throw const FormatException('The AI requirements response is invalid.');
    }
    final items = payload['requirements'] as List<Object?>;
    if (items.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The AI requirements response is invalid.');
    }
    return items
        .map((item) => RequirementDraft.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<ProjectRequirement>> createDrafts(
    String projectId,
    List<RequirementDraft> requirements,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _childUri(projectId, 'bulk'),
      idToken,
      body: {
        'requirements': [
          for (final requirement in requirements) requirement.toJson(),
        ],
      },
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException(
        'The saved requirements response is invalid.',
      );
    }
    return payload
        .map(
          (item) => ProjectRequirement.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<ProjectRequirement> create(
    String projectId,
    RequirementDraft requirement,
    String idToken,
  ) async {
    final created = await createDrafts(projectId, [requirement], idToken);
    if (created.isEmpty) {
      throw const FormatException('The saved requirement response is empty.');
    }
    return created.single;
  }

  Future<ProjectRequirement> update(
    String projectId,
    ProjectRequirement requirement,
    RequirementDraft changes,
    String idToken,
  ) async {
    final uri = _childUri(projectId, requirement.id);
    final response = await _request(
      'PUT',
      uri,
      idToken,
      body: changes.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException(
        'The updated requirement response is invalid.',
      );
    }
    return ProjectRequirement.fromJson(payload);
  }

  Future<void> delete(
    String projectId,
    String requirementId,
    String idToken,
  ) async {
    final uri = _childUri(projectId, requirementId);
    final response = await _request('DELETE', uri, idToken);
    await _ensureSuccess(response);
  }

  void close() => _client.close();

  Uri _projectRequirementsUri(String projectId) => Uri.parse(
    '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/requirements',
  );

  Uri _childUri(String projectId, String child) {
    final baseUri = _projectRequirementsUri(projectId);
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
      throw const ProjectStoreApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  ProjectStoreApiException _error(int statusCode, Object? payload) {
    var message = 'Requirements request failed (HTTP $statusCode).';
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
    return ProjectStoreApiException(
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
