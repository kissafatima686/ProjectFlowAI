import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test_app/projectflow_ai/application/team_api.dart';

void main() {
  test('loads verified workspace members and pending invites', () async {
    late TeamApi api;
    api = TeamApi(
      baseUrl: 'https://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/team');
        expect(request.headers['Authorization'], 'Bearer firebase-token');
        return http.Response(
          jsonEncode({
            'workspace_id': 'workspace-1',
            'workspace_name': 'ProjectFlow',
            'role': 'owner',
            'workspaces': [
              {
                'workspace_id': 'workspace-1',
                'name': 'ProjectFlow',
                'role': 'owner',
              },
            ],
            'members': [
              {
                'uid': 'owner-1',
                'email': 'owner@example.com',
                'full_name': 'Workspace Owner',
                'role': 'owner',
              },
            ],
            'invitations': [
              {
                'invitation_id': 'invite-1',
                'email': 'member@example.com',
                'expires_at': '2026-12-25T00:00:00+00:00',
              },
            ],
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    final workspace = await api.getTeam('firebase-token');

    expect(workspace.name, 'ProjectFlow');
    expect(workspace.members.single.fullName, 'Workspace Owner');
    expect(workspace.invitations.single.id, 'invite-1');
  });

  test('creates an invitation using an authenticated email request', () async {
    late TeamApi api;
    api = TeamApi(
      baseUrl: 'https://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/team/invitations');
        expect(request.headers['Authorization'], 'Bearer firebase-token');
        expect(jsonDecode(request.body), {'email': 'member@example.com'});
        return http.Response(
          '{"invitation_id":"invite-1","token":"one-time-secret","expires_at":"2026-12-25T00:00:00+00:00","workspace_name":"ProjectFlow"}',
          201,
        );
      }),
    );
    addTearDown(api.close);

    final invitation = await api.createInvitation(
      'member@example.com',
      'firebase-token',
    );

    expect(invitation.id, 'invite-1');
    expect(invitation.token, 'one-time-secret');
  });

  test('switches to a workspace using the authenticated API', () async {
    late TeamApi api;
    api = TeamApi(
      baseUrl: 'https://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/v1/team/active-workspace');
        expect(request.headers['Authorization'], 'Bearer firebase-token');
        expect(jsonDecode(request.body), {'workspace_id': 'workspace-2'});
        return http.Response(
          '{"workspace_id":"workspace-2","workspace_name":"Another workspace"}',
          200,
        );
      }),
    );
    addTearDown(api.close);

    await api.setActiveWorkspace('workspace-2', 'firebase-token');
  });

  test('accepts a one-time invitation and surfaces backend errors', () async {
    late TeamApi api;
    api = TeamApi(
      baseUrl: 'https://planner.test',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/team/invitations/invite-1/accept');
        expect(request.headers['Authorization'], 'Bearer verified-token');
        expect(jsonDecode(request.body), {'token': 'one-time-secret'});
        return http.Response(
          '{"detail":"Sign in with the email address this invitation was sent to."}',
          400,
        );
      }),
    );
    addTearDown(api.close);

    await expectLater(
      api.acceptInvitation(
        invitationId: 'invite-1',
        token: 'one-time-secret',
        idToken: 'verified-token',
      ),
      throwsA(
        isA<TeamApiException>().having(
          (error) => error.message,
          'message',
          'Sign in with the email address this invitation was sent to.',
        ),
      ),
    );
  });
}
