import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_store_api.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_plan.dart';

void main() {
  test(
    'generates and parses a saved plan from the authenticated stream',
    () async {
      final progress = <PlannerGenerationProgress>[];
      late ProjectStoreApi api;
      api = ProjectStoreApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/planner/generations');
          expect(request.headers['Authorization'], 'Bearer verified-token');
          expect(request.headers['Accept'], 'text/event-stream');
          expect(jsonDecode(request.body), _projectBriefJson());
          return http.Response.bytes(
            utf8.encode(
              'event: project\n'
              'data: {"project_id":"project-123","status":"generating"}\n\n'
              'event: phase\n'
              'data: {"project_id":"project-123","index":0,"total_phases":4,"phase":{"title":"Discovery","outcome":"Confirm scope.","tasks":["Interview users","Write requirements"]},"persisted":true}\n\n'
              'event: completed\n'
              'data: ${jsonEncode(_projectJson(status: 'complete'))}\n\n',
            ),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );
      addTearDown(api.close);

      final project = await api.generatePlan(
        _projectBrief(),
        'verified-token',
        onProgress: progress.add,
      );

      expect(project.projectId, 'project-123');
      expect(project.status, ProjectPlanStatus.complete);
      expect(progress, hasLength(2));
      expect(progress.last.completedPhases, 1);
      expect(progress.last.message, 'Discovery');
    },
  );

  test(
    'reports saved partial plan ID when generation emits an error',
    () async {
      late ProjectStoreApi api;
      api = ProjectStoreApi(
        baseUrl: 'http://planner.test',
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              'event: project\n'
              'data: {"project_id":"partial-123","status":"generating"}\n\n'
              'event: error\n'
              'data: {"project_id":"partial-123","status":"incomplete","message":"Plan generation stopped."}\n\n',
            ),
            200,
            headers: {'content-type': 'text/event-stream'},
          ),
        ),
      );
      addTearDown(api.close);

      await expectLater(
        api.generatePlan(_projectBrief(), 'verified-token'),
        throwsA(
          isA<ProjectStoreApiException>()
              .having(
                (error) => error.message,
                'message',
                'Plan generation stopped.',
              )
              .having((error) => error.projectId, 'projectId', 'partial-123'),
        ),
      );
    },
  );

  test('lists and parses projects with the Firebase bearer token', () async {
    late ProjectStoreApi api;
    api = ProjectStoreApi(
      baseUrl: 'http://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/planner/projects');
        expect(request.url.queryParameters, {'limit': '50'});
        expect(request.headers['Authorization'], 'Bearer verified-token');
        return http.Response.bytes(
          utf8.encode(jsonEncode([_projectJson()])),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.close);

    final projects = await api.listProjects('verified-token');

    expect(projects, hasLength(1));
    expect(projects.single.projectId, 'project-123');
    expect(projects.single.brief.name, 'Inventory Platform');
    expect(projects.single.phases.single.title, 'Discovery');
    expect(projects.single.status, ProjectPlanStatus.incomplete);
  });

  test(
    'archives and permanently deletes only through authenticated routes',
    () async {
      final requests = <http.Request>[];
      late ProjectStoreApi api;
      api = ProjectStoreApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response('{}', 200);
        }),
      );
      addTearDown(api.close);

      await api.setArchived('project-123', 'verified-token', archived: true);
      await api.deleteProject('project-123', 'verified-token');

      expect(requests.map((request) => request.method), ['PATCH', 'DELETE']);
      expect(requests.map((request) => request.url.path), [
        '/api/v1/planner/projects/project-123/archive',
        '/api/v1/planner/projects/project-123',
      ]);
      expect(requests.first.headers['Authorization'], 'Bearer verified-token');
      expect(jsonDecode(requests.first.body), {'archived': true});
    },
  );

  test('resumes an incomplete project from the completed SSE event', () async {
    late ProjectStoreApi api;
    api = ProjectStoreApi(
      baseUrl: 'http://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/planner/projects/project-123/resume');
        expect(request.headers['Authorization'], 'Bearer verified-token');
        return http.Response.bytes(
          utf8.encode(
            'event: completed\n'
            'data: ${jsonEncode(_projectJson(status: 'complete'))}\n\n',
          ),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }),
    );
    addTearDown(api.close);

    final project = await api.resumeProject('project-123', 'verified-token');

    expect(project.status, ProjectPlanStatus.complete);
    expect(project.projectId, 'project-123');
  });

  test('marks expired authentication responses as requiring sign-in', () async {
    late ProjectStoreApi api;
    api = ProjectStoreApi(
      baseUrl: 'http://planner.test',
      client: MockClient(
        (_) async => http.Response('{"detail":"Sign in again."}', 401),
      ),
    );
    addTearDown(api.close);

    await expectLater(
      api.listProjects('expired-token'),
      throwsA(
        isA<ProjectStoreApiException>()
            .having((error) => error.requiresSignIn, 'requiresSignIn', isTrue)
            .having((error) => error.message, 'message', 'Sign in again.'),
      ),
    );
  });

  test('shows backend validation details for invalid project briefs', () async {
    late ProjectStoreApi api;
    api = ProjectStoreApi(
      baseUrl: 'http://planner.test',
      client: MockClient(
        (_) async => http.Response(
          '{"detail":[{"msg":"Enter no more than 20 technologies."}]}',
          422,
        ),
      ),
    );
    addTearDown(api.close);

    await expectLater(
      api.generatePlan(_projectBrief(), 'verified-token'),
      throwsA(
        isA<ProjectStoreApiException>().having(
          (error) => error.message,
          'message',
          'Enter no more than 20 technologies.',
        ),
      ),
    );
  });
}

ProjectBrief _projectBrief() => const ProjectBrief(
  name: 'Inventory Platform',
  description: 'Manage inventory across locations.',
  projectType: 'Software development',
  estimatedDuration: '1–3 months',
  teamSize: '1–5 people',
  deliveryApproach: 'Agile / Scrum',
  objectives: 'Track stock levels.',
  technologies: ['Flutter'],
);

Map<String, Object?> _projectBriefJson() => {
  'name': 'Inventory Platform',
  'description': 'Manage inventory across locations.',
  'project_type': 'Software development',
  'estimated_duration': '1–3 months',
  'team_size': '1–5 people',
  'delivery_approach': 'Agile / Scrum',
  'objectives': 'Track stock levels.',
  'technologies': ['Flutter'],
};

Map<String, Object?> _projectJson({String status = 'incomplete'}) => {
  'project_id': 'project-123',
  'brief': {
    'name': 'Inventory Platform',
    'description': 'Manage inventory across locations.',
    'project_type': 'Software development',
    'estimated_duration': '1–3 months',
    'team_size': '1–5 people',
    'delivery_approach': 'Agile / Scrum',
    'objectives': 'Track stock levels.',
    'technologies': ['Flutter'],
  },
  'phases': [
    {
      'title': 'Discovery',
      'outcome': 'Confirm the project scope.',
      'tasks': ['Interview users', 'Write requirements'],
    },
  ],
  'assumptions': ['The team is available.'],
  'status': status,
  'created_at': '2026-01-10T12:00:00+00:00',
  'updated_at': '2026-01-11T12:00:00+00:00',
};
