import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test_app/projectflow_ai/application/auth_profile_api.dart';

void main() {
  test(
    'loads onboarding completion using the authenticated profile route',
    () async {
      late AuthProfileApi api;
      api = AuthProfileApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/auth/profile');
          expect(request.headers['Authorization'], 'Bearer verified-token');
          return http.Response('{"onboarding_complete":false}', 200);
        }),
      );
      addTearDown(api.close);

      expect(
        await api.hasCompletedOnboarding(idToken: 'verified-token'),
        isFalse,
      );
    },
  );

  test(
    'saves onboarding with a Firebase bearer token and profile data',
    () async {
      late AuthProfileApi api;
      api = AuthProfileApi(
        baseUrl: 'http://planner.test',
        client: MockClient((request) async {
          expect(request.method, 'PUT');
          expect(request.url.path, '/api/v1/auth/onboarding');
          expect(request.headers['Authorization'], 'Bearer verified-token');
          expect(jsonDecode(request.body), {
            'full_name': 'Ayesha Khan',
            'workspace_name': 'ProjectFlow',
            'organization_name': 'Example Labs',
            'team_size': '6–10 people',
            'role': 'Project Manager',
          });
          return http.Response('{"status":"onboarding_complete"}', 200);
        }),
      );
      addTearDown(api.close);

      await api.saveOnboarding(
        idToken: 'verified-token',
        profile: const AuthOnboardingProfile(
          fullName: 'Ayesha Khan',
          workspaceName: 'ProjectFlow',
          organizationName: 'Example Labs',
          teamSize: '6–10 people',
          role: 'Project Manager',
        ),
      );
    },
  );

  test(
    'shows backend errors instead of claiming profile save succeeded',
    () async {
      late AuthProfileApi api;
      api = AuthProfileApi(
        baseUrl: 'http://planner.test',
        client: MockClient(
          (_) async => http.Response(
            '{"detail":"Verify your email address before continuing."}',
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      addTearDown(api.close);

      await expectLater(
        api.saveOnboarding(
          idToken: 'unverified-token',
          profile: const AuthOnboardingProfile(
            fullName: 'Ayesha Khan',
            workspaceName: 'ProjectFlow',
            organizationName: 'Example Labs',
            teamSize: '6–10 people',
            role: 'Project Manager',
          ),
        ),
        throwsA(
          isA<AuthProfileApiException>().having(
            (error) => error.message,
            'message',
            'Verify your email address before continuing.',
          ),
        ),
      );
    },
  );
}
