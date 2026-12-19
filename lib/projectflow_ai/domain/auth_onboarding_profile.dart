class AuthOnboardingProfile {
  const AuthOnboardingProfile({
    required this.fullName,
    required this.workspaceName,
    required this.organizationName,
    required this.teamSize,
    required this.role,
  });

  final String fullName;
  final String workspaceName;
  final String organizationName;
  final String teamSize;
  final String role;

  Map<String, Object?> toJson() => {
    'full_name': fullName,
    'workspace_name': workspaceName,
    'organization_name': organizationName,
    'team_size': teamSize,
    'role': role,
  };
}
