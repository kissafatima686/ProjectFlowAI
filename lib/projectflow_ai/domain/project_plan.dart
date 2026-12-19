class ProjectBrief {
  const ProjectBrief({
    required this.name,
    required this.description,
    required this.projectType,
    required this.estimatedDuration,
    required this.teamSize,
    required this.deliveryApproach,
    required this.objectives,
    required this.technologies,
  });

  final String name;
  final String description;
  final String projectType;
  final String estimatedDuration;
  final String teamSize;
  final String deliveryApproach;
  final String objectives;
  final List<String> technologies;

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'project_type': projectType,
    'estimated_duration': estimatedDuration,
    'team_size': teamSize,
    'delivery_approach': deliveryApproach,
    'objectives': objectives,
    'technologies': technologies,
  };

  factory ProjectBrief.fromJson(Map<String, dynamic> json) {
    final technologies = json['technologies'];
    if (technologies is! List<Object?> ||
        technologies.any((technology) => technology is! String)) {
      throw const FormatException('Invalid project brief response.');
    }
    return ProjectBrief(
      name: _requiredString(json, 'name'),
      description: _requiredString(json, 'description'),
      projectType: _requiredString(json, 'project_type'),
      estimatedDuration: _requiredString(json, 'estimated_duration'),
      teamSize: _requiredString(json, 'team_size'),
      deliveryApproach: _requiredString(json, 'delivery_approach'),
      objectives: _requiredString(json, 'objectives'),
      technologies: technologies.cast<String>(),
    );
  }
}

class ProjectPlanPhase {
  const ProjectPlanPhase({
    required this.title,
    required this.outcome,
    required this.tasks,
  });

  final String title;
  final String outcome;
  final List<String> tasks;

  factory ProjectPlanPhase.fromJson(Map<String, dynamic> json) {
    final tasks = json['tasks'];
    if (tasks is! List<Object?> || tasks.any((task) => task is! String)) {
      throw const FormatException('Invalid project phase response.');
    }
    return ProjectPlanPhase(
      title: _requiredString(json, 'title'),
      outcome: _requiredString(json, 'outcome'),
      tasks: tasks.cast<String>(),
    );
  }
}

class ProjectPlan {
  const ProjectPlan({
    required this.brief,
    required this.phases,
    required this.assumptions,
    this.projectId,
    this.status = ProjectPlanStatus.complete,
    this.createdAt,
    this.updatedAt,
    this.archivedAt,
  });

  final ProjectBrief brief;
  final List<ProjectPlanPhase> phases;
  final List<String> assumptions;
  final String? projectId;
  final ProjectPlanStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? archivedAt;

  factory ProjectPlan.fromJson(Map<String, dynamic> json) {
    final brief = json['brief'];
    final rawPhases = json['phases'];
    final rawAssumptions = json['assumptions'];
    if (brief is! Map<String, dynamic> ||
        rawPhases is! List<Object?> ||
        rawAssumptions is! List<Object?> ||
        rawAssumptions.any((assumption) => assumption is! String) ||
        rawPhases.any((phase) => phase is! Map<String, dynamic>)) {
      throw const FormatException('Invalid project response from backend.');
    }

    final status = switch (json['status']) {
      'generating' => ProjectPlanStatus.generating,
      'incomplete' => ProjectPlanStatus.incomplete,
      'complete' => ProjectPlanStatus.complete,
      _ => throw const FormatException('Unknown project status.'),
    };
    return ProjectPlan(
      projectId: json['project_id'] as String?,
      status: status,
      createdAt: _parseTimestamp(json['created_at']),
      updatedAt: _parseTimestamp(json['updated_at']),
      archivedAt: _parseTimestamp(json['archived_at']),
      brief: ProjectBrief.fromJson(brief),
      phases: rawPhases
          .map(
            (phase) => ProjectPlanPhase.fromJson(phase as Map<String, dynamic>),
          )
          .toList(growable: false),
      assumptions: rawAssumptions.cast<String>(),
    );
  }
}

enum ProjectPlanStatus { generating, incomplete, complete }

DateTime? _parseTimestamp(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid project response from backend.');
  }
  return value;
}
