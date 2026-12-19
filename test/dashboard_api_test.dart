import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test_app/projectflow_ai/application/dashboard_api.dart';

void main() {
  test('loads authenticated project overview data', () async {
    late DashboardApi api;
    api = DashboardApi(
      baseUrl: 'https://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/dashboard/overview');
        expect(request.headers['Accept'], 'application/json');
        expect(request.headers['Authorization'], 'Bearer verified-token');
        return http.Response(
          jsonEncode({
            'total_projects': 3,
            'active_projects': 1,
            'completed_projects': 1,
            'archived_projects': 1,
            'recent_projects': [
              {
                'project_id': 'project-1',
                'name': 'Inventory Platform',
                'status': 'complete',
                'updated_at': '2026-12-19T10:00:00+00:00',
                'completed_phases': 4,
                'archived': false,
              },
            ],
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    final overview = await api.getOverview('verified-token');

    expect(overview.totalProjects, 3);
    expect(overview.activeProjects, 1);
    expect(overview.recentProjects.single.name, 'Inventory Platform');
    expect(overview.recentProjects.single.completedPhases, 4);
  });

  test('surfaces FastAPI detail arrays and sign-in requirement', () async {
    late DashboardApi api;
    api = DashboardApi(
      baseUrl: 'https://planner.test',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'detail': [
              {'msg': 'token expired'},
              {'msg': 'sign in again'},
            ],
          }),
          401,
        ),
      ),
    );
    addTearDown(api.close);

    await expectLater(
      api.getOverview('expired-token'),
      throwsA(
        isA<DashboardApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having((error) => error.requiresSignIn, 'requiresSignIn', isTrue)
            .having(
              (error) => error.message,
              'message',
              'token expired sign in again',
            ),
      ),
    );
  });

  test('rejects invalid dashboard field types', () async {
    late DashboardApi api;
    api = DashboardApi(
      baseUrl: 'https://planner.test',
      client: MockClient(
        (_) async => http.Response(
          '{"total_projects":"3","active_projects":0,"completed_projects":0,"archived_projects":0,"recent_projects":[]}',
          200,
        ),
      ),
    );
    addTearDown(api.close);

    await expectLater(
      api.getOverview('verified-token'),
      throwsA(isA<FormatException>()),
    );
  });
}
