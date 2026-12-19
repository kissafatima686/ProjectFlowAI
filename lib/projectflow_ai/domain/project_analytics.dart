class SprintAnalyticsSummary {
  const SprintAnalyticsSummary({
    required this.sprintId,
    required this.name,
    required this.status,
    required this.plannedPoints,
    required this.completedPoints,
    required this.capacityPoints,
  });

  final String sprintId;
  final String name;
  final String status;
  final int plannedPoints;
  final int completedPoints;
  final int capacityPoints;

  factory SprintAnalyticsSummary.fromJson(Map<String, dynamic> json) =>
      SprintAnalyticsSummary(
        sprintId: _requiredString(json, 'sprint_id'),
        name: _requiredString(json, 'name'),
        status: _requiredString(json, 'status'),
        plannedPoints: _requiredInt(json, 'planned_points'),
        completedPoints: _requiredInt(json, 'completed_points'),
        capacityPoints: _requiredInt(json, 'capacity_points'),
      );
}

class WorkloadEntry {
  const WorkloadEntry({
    required this.label,
    required this.points,
    required this.percent,
  });

  final String label;
  final int points;
  final int percent;

  factory WorkloadEntry.fromJson(Map<String, dynamic> json) => WorkloadEntry(
    label: _requiredString(json, 'label'),
    points: _requiredInt(json, 'points'),
    percent: _requiredInt(json, 'percent'),
  );
}

class ProjectAnalytics {
  const ProjectAnalytics({
    required this.projectId,
    required this.projectName,
    required this.completionPercent,
    required this.completedTasks,
    required this.totalTasks,
    required this.completedStoryPoints,
    required this.totalStoryPoints,
    required this.avgVelocity,
    required this.healthScore,
    required this.healthLabel,
    required this.openRisks,
    required this.criticalRisks,
    required this.totalRequirements,
    required this.totalUserStories,
    required this.totalSprints,
    required this.sprintSummaries,
    required this.workload,
    required this.insightTitle,
    required this.insightSummary,
    required this.insightBadge,
  });

  final String projectId;
  final String projectName;
  final int completionPercent;
  final int completedTasks;
  final int totalTasks;
  final int completedStoryPoints;
  final int totalStoryPoints;
  final int avgVelocity;
  final int healthScore;
  final String healthLabel;
  final int openRisks;
  final int criticalRisks;
  final int totalRequirements;
  final int totalUserStories;
  final int totalSprints;
  final List<SprintAnalyticsSummary> sprintSummaries;
  final List<WorkloadEntry> workload;
  final String insightTitle;
  final String insightSummary;
  final String insightBadge;

  String toMarkdownReport() {
    final buffer = StringBuffer()
      ..writeln('# $projectName — Analytics Report')
      ..writeln('- Completion: $completionPercent% ($completedTasks/$totalTasks tasks)')
      ..writeln('- Story points: $completedStoryPoints/$totalStoryPoints')
      ..writeln('- Average velocity: $avgVelocity pts/sprint')
      ..writeln('- Health score: $healthScore ($healthLabel)')
      ..writeln('- Open risks: $openRisks ($criticalRisks critical)')
      ..writeln('- Requirements: $totalRequirements | User stories: $totalUserStories | Sprints: $totalSprints')
      ..writeln()
      ..writeln('## Insight: $insightTitle')
      ..writeln(insightSummary);
    return buffer.toString();
  }

  factory ProjectAnalytics.fromJson(Map<String, dynamic> json) {
    final rawSprints = json['sprint_summaries'];
    final rawWorkload = json['workload'];
    if (rawSprints is! List<Object?> ||
        rawSprints.any((item) => item is! Map<String, dynamic>) ||
        rawWorkload is! List<Object?> ||
        rawWorkload.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('Invalid analytics response from backend.');
    }
    return ProjectAnalytics(
      projectId: _requiredString(json, 'project_id'),
      projectName: _requiredString(json, 'project_name'),
      completionPercent: _requiredInt(json, 'completion_percent'),
      completedTasks: _requiredInt(json, 'completed_tasks'),
      totalTasks: _requiredInt(json, 'total_tasks'),
      completedStoryPoints: _requiredInt(json, 'completed_story_points'),
      totalStoryPoints: _requiredInt(json, 'total_story_points'),
      avgVelocity: _requiredInt(json, 'avg_velocity'),
      healthScore: _requiredInt(json, 'health_score'),
      healthLabel: _requiredString(json, 'health_label'),
      openRisks: _requiredInt(json, 'open_risks'),
      criticalRisks: _requiredInt(json, 'critical_risks'),
      totalRequirements: _requiredInt(json, 'total_requirements'),
      totalUserStories: _requiredInt(json, 'total_user_stories'),
      totalSprints: _requiredInt(json, 'total_sprints'),
      sprintSummaries: rawSprints
          .map(
            (item) =>
                SprintAnalyticsSummary.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
      workload: rawWorkload
          .map((item) => WorkloadEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      insightTitle: _requiredString(json, 'insight_title'),
      insightSummary: _requiredString(json, 'insight_summary'),
      insightBadge: _requiredString(json, 'insight_badge'),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid analytics response from backend.');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int) {
    throw const FormatException('Invalid analytics response from backend.');
  }
  return value;
}
