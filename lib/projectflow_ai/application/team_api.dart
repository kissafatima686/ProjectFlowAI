import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/team_workspace.dart';

export '../domain/team_workspace.dart';

class TeamApiException implements Exception {
  const TeamApiException(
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

class TeamApi {
  TeamApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'PROJECTFLOW_API_URL',
            defaultValue: 'http://127.0.0.1:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  Future<TeamWorkspace> getTeam(String idToken) async {
    final response = await _send(
      http.Request('GET', Uri.parse('$_baseUrl/api/v1/team'))
        ..headers.addAll(_headers(idToken)),
    );
    return TeamWorkspace.fromJson(await _readSuccess(response));
  }

  Future<void> setActiveWorkspace(String workspaceId, String idToken) async {
    final request =
        http.Request(
            'PUT',
            Uri.parse('$_baseUrl/api/v1/team/active-workspace'),
          )
          ..headers.addAll(_headers(idToken))
          ..headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({'workspace_id': workspaceId});
    await _ensureSuccess(await _send(request));
  }

  Future<CreatedTeamInvitation> createInvitation(
    String email,
    String idToken,
  ) async {
    final request =
        http.Request('POST', Uri.parse('$_baseUrl/api/v1/team/invitations'))
          ..headers.addAll(_headers(idToken))
          ..headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({'email': email});
    return CreatedTeamInvitation.fromJson(
      await _readSuccess(await _send(request)),
    );
  }

  Future<void> cancelInvitation(String invitationId, String idToken) async {
    final request = http.Request(
      'DELETE',
      Uri.parse(
        '$_baseUrl/api/v1/team/invitations/${Uri.encodeComponent(invitationId)}',
      ),
    )..headers.addAll(_headers(idToken));
    await _ensureSuccess(await _send(request));
  }

  Future<void> removeMember(String memberId, String idToken) async {
    final request = http.Request(
      'DELETE',
      Uri.parse(
        '$_baseUrl/api/v1/team/members/${Uri.encodeComponent(memberId)}',
      ),
    )..headers.addAll(_headers(idToken));
    await _ensureSuccess(await _send(request));
  }

  Future<void> acceptInvitation({
    required String invitationId,
    required String token,
    required String idToken,
  }) async {
    final request = http.Request(
      'POST',
      Uri.parse(
        '$_baseUrl/api/v1/team/invitations/${Uri.encodeComponent(invitationId)}/accept',
      ),
    )..headers.addAll(_headers(idToken));
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({'token': token});
    await _ensureSuccess(await _send(request));
  }

  void close() => _client.close();

  Future<void> _ensureSuccess(http.StreamedResponse response) async {
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseError(response.statusCode, body);
    }
  }

  Future<Map<String, dynamic>> _readSuccess(
    http.StreamedResponse response,
  ) async {
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseError(response.statusCode, body);
    }
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('The team response is invalid.');
    }
    return payload;
  }

  TeamApiException _responseError(int statusCode, String body) {
    var message = 'Could not complete the team request.';
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        final detail = payload['detail'];
        if (detail is String && detail.isNotEmpty) {
          message = detail;
        } else if (detail is List<Object?>) {
          final details = detail
              .whereType<Map<String, dynamic>>()
              .map((item) => item['msg'])
              .whereType<String>()
              .where((item) => item.isNotEmpty)
              .toList(growable: false);
          if (details.isNotEmpty) {
            message = details.join(' ');
          }
        }
      } else {
        message = 'The ProjectFlow backend returned an invalid response.';
      }
    } on FormatException {
      message = 'The ProjectFlow backend returned an invalid response.';
    }
    return TeamApiException(
      message,
      statusCode: statusCode,
      requiresSignIn: statusCode == 401 || statusCode == 403,
    );
  }

  Map<String, String> _headers(String idToken) => {
    'Accept': 'application/json',
    'Authorization': 'Bearer $idToken',
  };

  Future<http.StreamedResponse> _send(http.Request request) async {
    try {
      return await _client.send(request);
    } on http.ClientException {
      throw const TeamApiException(
        'Could not reach the ProjectFlow backend. Check that the API is running.',
      );
    }
  }
}
