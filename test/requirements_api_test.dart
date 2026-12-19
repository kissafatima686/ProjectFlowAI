import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test_app/projectflow_ai/application/requirements_api.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_requirement.dart';

void main() {
  test('loads project requirements with Firebase authorization', () async {
    late RequirementsApi api;
    api = RequirementsApi(
      baseUrl: 'http://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(
          request.url.path,
          '/api/v1/planner/projects/project-123/requirements',
        );
        expect(request.headers['Authorization'], 'Bearer verified-token');
        return http.Response.bytes(
          utf8.encode(jsonEncode([_requirementJson()])),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.close);

    final requirements = await api.list('project-123', 'verified-token');

    expect(requirements, hasLength(1));
    expect(requirements.single.id, 'req-abcdef123456');
    expect(requirements.single.status, 'In review');
  });

  test(
    'AI suggestions are returned as drafts and are not saved automatically',
    () async {
      late RequirementsApi api;
      api = RequirementsApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url.path,
            '/api/v1/planner/projects/project-123/requirements/generate',
          );
          return http.Response(
            jsonEncode({
              'requirements': [
                {
                  'title': 'Track quantities',
                  'description': 'The system tracks available quantities.',
                  'requirement_type': 'Functional',
                  'priority': 'Must have',
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(api.close);

      final drafts = await api.generateDrafts('project-123', 'verified-token');

      expect(drafts, hasLength(1));
      expect(drafts.single.status, 'Draft');
    },
  );

  test('saves reviewed drafts in one request', () async {
    late RequirementsApi api;
    api = RequirementsApi(
      baseUrl: 'http://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.path,
          '/api/v1/planner/projects/project-123/requirements/bulk',
        );
        expect(jsonDecode(request.body), {
          'requirements': [
            {
              'title': 'Track quantities',
              'description': 'The system tracks available quantities.',
              'requirement_type': 'Functional',
              'priority': 'Must have',
              'status': 'Draft',
            },
          ],
        });
        return http.Response.bytes(
          utf8.encode(jsonEncode([_requirementJson()])),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.close);

    final created = await api.createDrafts('project-123', [
      const RequirementDraft(
        title: 'Track quantities',
        description: 'The system tracks available quantities.',
        type: 'Functional',
        priority: 'Must have',
      ),
    ], 'verified-token');

    expect(created.single.id, 'req-abcdef123456');
  });

  test(
    'updates and deletes a requirement through its project-scoped routes',
    () async {
      final requests = <http.Request>[];
      late RequirementsApi api;
      api = RequirementsApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'PUT') {
            return http.Response.bytes(
              utf8.encode(jsonEncode(_requirementJson())),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            '{"status":"deleted","requirement_id":"req-abcdef123456"}',
            200,
          );
        }),
      );
      addTearDown(api.close);

      final existing = ProjectRequirement.fromJson(_requirementJson());
      await api.update(
        'project-123',
        existing,
        const RequirementDraft(
          title: 'Track quantities',
          description: 'The system tracks available quantities.',
          type: 'Functional',
          priority: 'Must have',
          status: 'Approved',
        ),
        'verified-token',
      );
      await api.delete('project-123', existing.id, 'verified-token');

      expect(requests.map((request) => request.method), ['PUT', 'DELETE']);
      expect(
        requests.first.url.path,
        '/api/v1/planner/projects/project-123/requirements/req-abcdef123456',
      );
      expect(requests.first.headers['Authorization'], 'Bearer verified-token');
      expect(jsonDecode(requests.first.body)['status'], 'Approved');
    },
  );
}

Map<String, Object?> _requirementJson() => {
  'requirement_id': 'req-abcdef123456',
  'title': 'Track quantities',
  'description': 'The system tracks available quantities.',
  'requirement_type': 'Functional',
  'priority': 'Must have',
  'status': 'In review',
  'created_at': '2026-12-18T12:00:00+00:00',
  'updated_at': '2026-12-18T12:00:00+00:00',
};
