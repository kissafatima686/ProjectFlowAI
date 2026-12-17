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
}

class ProjectPlan {
  const ProjectPlan({
    required this.brief,
    required this.phases,
    required this.assumptions,
  });

  final ProjectBrief brief;
  final List<ProjectPlanPhase> phases;
  final List<String> assumptions;
}
