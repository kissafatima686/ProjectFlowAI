import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/project_risk.dart';

export '../domain/project_risk.dart';

class RisksApiException implements Exception {
  const RisksApiException(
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

class RisksApi {
  RisksApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<List<ProjectRisk>> list(String projectId, String idToken) async {
    final response = await _request(
      'GET',
      _projectRisksUri(projectId),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The risks response is invalid.');
    }
    return payload
        .map((item) => ProjectRisk.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<RiskAnalysisResult> analyze(String projectId, String idToken) async {
    final response = await _request(
      'POST',
      _childUri(projectId, 'analyze'),
      idToken,
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The AI risk analysis response is invalid.');
    }
    return RiskAnalysisResult.fromJson(payload);
  }

  Future<List<ProjectRisk>> createBulk(
    String projectId,
    List<RiskDraft> risks,
    String idToken,
  ) async {
    final response = await _request(
      'POST',
      _childUri(projectId, 'bulk'),
      idToken,
      body: {
        'risks': [for (final risk in risks) risk.toJson()],
      },
    );
    final payload = await _decodeResponse(response);
    if (payload is! List<Object?> ||
        payload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('The saved risks response is invalid.');
    }
    return payload
        .map((item) => ProjectRisk.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<ProjectRisk> create(
    String projectId,
    RiskDraft risk,
    String idToken,
  ) async {
    final created = await createBulk(projectId, [risk], idToken);
    if (created.isEmpty) {
      throw const FormatException('The saved risk response is empty.');
    }
    return created.single;
  }

  Future<ProjectRisk> update(
    String projectId,
    String riskId,
    RiskDraft changes,
    String idToken,
  ) async {
    final response = await _request(
      'PUT',
      _childUri(projectId, riskId),
      idToken,
      body: changes.toJson(),
    );
    final payload = await _decodeResponse(response);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The updated risk response is invalid.');
    }
    return ProjectRisk.fromJson(payload);
  }

  Future<void> delete(String projectId, String riskId, String idToken) async {
    final response = await _request(
      'DELETE',
      _childUri(projectId, riskId),
      idToken,
    );
    await _ensureSuccess(response);
  }

  void close() => _client.close();

  Uri _projectRisksUri(String projectId) => Uri.parse(
    '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/risks',
  );

  Uri _childUri(String projectId, String child) {
    final baseUri = _projectRisksUri(projectId);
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
      throw const RisksApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  RisksApiException _error(int statusCode, Object? payload) {
    var message = 'Risks request failed (HTTP $statusCode).';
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
    return RisksApiException(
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
