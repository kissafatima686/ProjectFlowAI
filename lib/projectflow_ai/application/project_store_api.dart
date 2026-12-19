import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/project_plan.dart';

class ProjectStoreApiException implements Exception {
  const ProjectStoreApiException(
    this.message, {
    this.statusCode,
    this.requiresSignIn = false,
    this.projectId,
  });

  final String message;
  final int? statusCode;
  final bool requiresSignIn;
  final String? projectId;

  @override
  String toString() => message;
}

class ProjectStoreApi {
  ProjectStoreApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<ProjectPlan> generatePlan(
    ProjectBrief brief,
    String idToken, {
    PlannerProgressCallback? onProgress,
  }) async {
    final request =
        http.Request('POST', Uri.parse('$_baseUrl/api/v1/planner/generations'))
          ..headers.addAll({
            'Accept': 'text/event-stream',
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          });
    request.body = jsonEncode(brief.toJson());
    final response = await _send(request);
    if (response.statusCode != 200) {
      throw _httpError(
        response.statusCode,
        await response.stream.bytesToString(),
      );
    }

    String? eventName;
    final data = <String>[];
    String? projectId;
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.isEmpty) {
        final plan = _readGenerationEvent(
          eventName,
          data,
          onProgress: onProgress,
          projectId: projectId,
        );
        if (eventName == 'project' && data.isNotEmpty) {
          projectId = _eventData(data)['project_id'] as String?;
        }
        if (plan != null) return plan;
        eventName = null;
        data.clear();
      } else if (line.startsWith('event:')) {
        eventName = line.substring('event:'.length).trim();
      } else if (line.startsWith('data:')) {
        data.add(line.substring('data:'.length).trimLeft());
      }
    }
    final plan = _readGenerationEvent(
      eventName,
      data,
      onProgress: onProgress,
      projectId: projectId,
    );
    if (plan != null) return plan;
    throw ProjectStoreApiException(
      'The plan stream ended before it was complete.',
      projectId: projectId,
    );
  }

  Future<List<ProjectPlan>> listProjects(String idToken) async {
    final request =
        http.Request(
            'GET',
            Uri.parse('$_baseUrl/api/v1/planner/projects?limit=50'),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
          });
    final response = await _send(request);
    final body = await response.stream.bytesToString();
    if (response.statusCode != 200) {
      throw _httpError(response.statusCode, body);
    }

    final payload = jsonDecode(body);
    if (payload is! List<Object?>) {
      throw const FormatException('The project list response is invalid.');
    }
    return payload
        .map((project) => ProjectPlan.fromJson(project as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> setArchived(
    String projectId,
    String idToken, {
    required bool archived,
  }) async {
    final request =
        http.Request(
            'PATCH',
            Uri.parse(
              '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/archive',
            ),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          });
    request.body = jsonEncode({'archived': archived});
    final response = await _send(request);
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _httpError(response.statusCode, body);
    }
  }

  Future<void> deleteProject(String projectId, String idToken) async {
    final request =
        http.Request(
            'DELETE',
            Uri.parse(
              '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}',
            ),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $idToken',
          });
    final response = await _send(request);
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _httpError(response.statusCode, body);
    }
  }

  Future<ProjectPlan> resumeProject(String projectId, String idToken) async {
    final request =
        http.Request(
            'POST',
            Uri.parse(
              '$_baseUrl/api/v1/planner/projects/${Uri.encodeComponent(projectId)}/resume',
            ),
          )
          ..headers.addAll({
            'Accept': 'text/event-stream',
            'Authorization': 'Bearer $idToken',
          });
    final response = await _send(request);
    if (response.statusCode != 200) {
      throw _httpError(
        response.statusCode,
        await response.stream.bytesToString(),
      );
    }

    String? eventName;
    final data = <String>[];
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.isEmpty) {
        final plan = _readResumeEvent(eventName, data);
        if (plan != null) return plan;
        eventName = null;
        data.clear();
      } else if (line.startsWith('event:')) {
        eventName = line.substring('event:'.length).trim();
      } else if (line.startsWith('data:')) {
        data.add(line.substring('data:'.length).trimLeft());
      }
    }
    final plan = _readResumeEvent(eventName, data);
    if (plan != null) return plan;
    throw const ProjectStoreApiException(
      'The plan stream ended before it was complete.',
    );
  }

  void close() => _client.close();

  Future<http.StreamedResponse> _send(http.Request request) async {
    try {
      return await _client.send(request);
    } on http.ClientException {
      throw const ProjectStoreApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }

  ProjectPlan? _readResumeEvent(String? eventName, List<String> data) {
    if (eventName == null || data.isEmpty) return null;
    final payload = _eventData(data);
    if (eventName == 'completed') return ProjectPlan.fromJson(payload);
    if (eventName == 'error') {
      throw ProjectStoreApiException(
        payload['message'] as String? ?? 'Plan resume failed. Please retry.',
        projectId: payload['project_id'] as String?,
      );
    }
    return null;
  }

  ProjectPlan? _readGenerationEvent(
    String? eventName,
    List<String> data, {
    required PlannerProgressCallback? onProgress,
    required String? projectId,
  }) {
    if (eventName == null || data.isEmpty) return null;
    final payload = _eventData(data);
    if (eventName == 'project') {
      onProgress?.call(
        const PlannerGenerationProgress(
          completedPhases: 0,
          totalPhases: 4,
          message: 'Preparing your project plan...',
        ),
      );
    } else if (eventName == 'phase') {
      final phase = payload['phase'];
      final index = payload['index'];
      final total = payload['total_phases'];
      if (phase is Map<String, dynamic> &&
          index is int &&
          total is int &&
          phase['title'] is String) {
        onProgress?.call(
          PlannerGenerationProgress(
            completedPhases: index + 1,
            totalPhases: total,
            message: phase['title'] as String,
          ),
        );
      }
    } else if (eventName == 'completed') {
      return ProjectPlan.fromJson(payload);
    } else if (eventName == 'error') {
      throw ProjectStoreApiException(
        payload['message'] as String? ??
            'Plan generation failed. Please retry.',
        projectId: payload['project_id'] as String? ?? projectId,
      );
    }
    return null;
  }

  Map<String, dynamic> _eventData(List<String> data) {
    final payload = jsonDecode(data.join('\n'));
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The plan stream returned invalid data.');
    }
    return payload;
  }

  ProjectStoreApiException _httpError(int statusCode, String body) {
    var message = 'Project request failed (HTTP $statusCode).';
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic> &&
          payload['detail'] is String &&
          (payload['detail'] as String).isNotEmpty) {
        message = payload['detail'] as String;
      } else if (payload is Map<String, dynamic> &&
          payload['detail'] is List<Object?>) {
        final details = (payload['detail'] as List<Object?>)
            .whereType<Map<String, dynamic>>()
            .map((item) => item['msg'])
            .whereType<String>()
            .where((item) => item.isNotEmpty)
            .toList(growable: false);
        if (details.isNotEmpty) {
          message = details.join(' ');
        }
      }
    } on FormatException {
      message = 'Project request failed (HTTP $statusCode).';
    }
    return ProjectStoreApiException(
      message,
      statusCode: statusCode,
      requiresSignIn: statusCode == 401 || statusCode == 403,
    );
  }
}

typedef PlannerProgressCallback = void Function(
  PlannerGenerationProgress progress,
);

class PlannerGenerationProgress {
  const PlannerGenerationProgress({
    required this.completedPhases,
    required this.totalPhases,
    required this.message,
  });

  final int completedPhases;
  final int totalPhases;
  final String message;
}
