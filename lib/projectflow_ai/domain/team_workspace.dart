class TeamMember {
  const TeamMember({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.role,
  });

  final String uid;
  final String email;
  final String fullName;
  final String role;

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
    uid: _stringValue(json, 'uid'),
    email: _stringValue(json, 'email'),
    fullName: _stringValue(json, 'full_name'),
    role: _stringValue(json, 'role'),
  );
}

class WorkspaceChoice {
  const WorkspaceChoice({
    required this.id,
    required this.name,
    required this.role,
  });

  final String id;
  final String name;
  final String role;

  factory WorkspaceChoice.fromJson(Map<String, dynamic> json) =>
      WorkspaceChoice(
        id: _stringValue(json, 'workspace_id'),
        name: _stringValue(json, 'name'),
        role: _stringValue(json, 'role'),
      );
}

class TeamInvitation {
  const TeamInvitation({
    required this.id,
    required this.email,
    required this.expiresAt,
  });

  final String id;
  final String email;
  final String expiresAt;

  factory TeamInvitation.fromJson(Map<String, dynamic> json) => TeamInvitation(
    id: _stringValue(json, 'invitation_id'),
    email: _stringValue(json, 'email'),
    expiresAt: _stringValue(json, 'expires_at'),
  );
}

class TeamWorkspace {
  const TeamWorkspace({
    required this.id,
    required this.name,
    required this.role,
    required this.workspaces,
    required this.members,
    required this.invitations,
  });

  final String id;
  final String name;
  final String role;
  final List<WorkspaceChoice> workspaces;
  final List<TeamMember> members;
  final List<TeamInvitation> invitations;

  factory TeamWorkspace.fromJson(Map<String, dynamic> json) {
    final members = json['members'];
    final invitations = json['invitations'];
    final workspaces = json['workspaces'];
    if (members is! List<Object?> ||
        invitations is! List<Object?> ||
        workspaces is! List<Object?>) {
      throw const FormatException('The team response is invalid.');
    }
    return TeamWorkspace(
      id: _stringValue(json, 'workspace_id'),
      name: _stringValue(json, 'workspace_name'),
      role: _stringValue(json, 'role'),
      workspaces: workspaces
          .map((workspace) => WorkspaceChoice.fromJson(_mapValue(workspace)))
          .toList(growable: false),
      members: members
          .map((member) => TeamMember.fromJson(_mapValue(member)))
          .toList(growable: false),
      invitations: invitations
          .map((invite) => TeamInvitation.fromJson(_mapValue(invite)))
          .toList(growable: false),
    );
  }
}

class CreatedTeamInvitation {
  const CreatedTeamInvitation({
    required this.id,
    required this.token,
    required this.expiresAt,
  });

  final String id;
  final String token;
  final String expiresAt;

  factory CreatedTeamInvitation.fromJson(Map<String, dynamic> json) =>
      CreatedTeamInvitation(
        id: _stringValue(json, 'invitation_id'),
        token: _stringValue(json, 'token'),
        expiresAt: _stringValue(json, 'expires_at'),
      );
}

Map<String, dynamic> _mapValue(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('The team response is invalid.');
}

String _stringValue(Map<String, dynamic> value, String key) {
  final result = value[key];
  if (result is String) return result;
  throw const FormatException('The team response is invalid.');
}
