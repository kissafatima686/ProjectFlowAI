class DashboardProject {
  const DashboardProject({
    required this.id,
    required this.name,
    required this.status,
    required this.updatedAt,
    required this.completedPhases,
    required this.archived,
  });

  final String id;
  final String name;
  final String status;
  final DateTime updatedAt;
  final int completedPhases;
  final bool archived;

  factory DashboardProject.fromJson(Map<String, dynamic> json) {
    final status = _requiredString(json, 'status');
    if (!const {'complete', 'generating', 'incomplete'}.contains(status)) {
      throw const FormatException('Unknown dashboard project status.');
    }
    return DashboardProject(
      id: _requiredString(json, 'project_id'),
      name: _requiredString(json, 'name'),
      status: status,
      updatedAt: _requiredDate(json, 'updated_at'),
      completedPhases: _requiredInt(json, 'completed_phases'),
      archived: _requiredBool(json, 'archived'),
    );
  }

  Map<String, Object?> toJson() => {
    'project_id': id,
    'name': name,
    'status': status,
    'updated_at': updatedAt.toIso8601String(),
    'completed_phases': completedPhases,
    'archived': archived,
  };
}

class DashboardOverview {
  const DashboardOverview({
    required this.totalProjects,
    required this.activeProjects,
    required this.completedProjects,
    required this.archivedProjects,
    required this.recentProjects,
  });

  final int totalProjects;
  final int activeProjects;
  final int completedProjects;
  final int archivedProjects;
  final List<DashboardProject> recentProjects;

  factory DashboardOverview.fromJson(Map<String, dynamic> json) {
    final projects = json['recent_projects'];
    if (projects is! List<Object?> ||
        projects.any((project) => project is! Map<String, dynamic>)) {
      throw const FormatException('Invalid dashboard project list response.');
    }
    return DashboardOverview(
      totalProjects: _requiredInt(json, 'total_projects'),
      activeProjects: _requiredInt(json, 'active_projects'),
      completedProjects: _requiredInt(json, 'completed_projects'),
      archivedProjects: _requiredInt(json, 'archived_projects'),
      recentProjects: projects
          .map(
            (project) =>
                DashboardProject.fromJson(project as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
    'total_projects': totalProjects,
    'active_projects': activeProjects,
    'completed_projects': completedProjects,
    'archived_projects': archivedProjects,
    'recent_projects': recentProjects
        .map((project) => project.toJson())
        .toList(growable: false),
  };
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid dashboard response: $key must be text.');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int) {
    throw FormatException(
      'Invalid dashboard response: $key must be an integer.',
    );
  }
  return value;
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw FormatException('Invalid dashboard response: $key must be boolean.');
  }
  return value;
}

DateTime _requiredDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid dashboard response: $key must be a date.');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid dashboard response: $key must be a date.');
  }
  return parsed;
}
