class SprintDraft {
  const SprintDraft({
    required this.name,
    this.goal = '',
    required this.startDate,
    required this.endDate,
    this.capacityPoints = 60,
    this.status = 'Planned',
    this.taskIds = const [],
  });

  final String name;
  final String goal;
  final String startDate;
  final String endDate;
  final int capacityPoints;
  final String status;
  final List<String> taskIds;

  Map<String, Object?> toJson() => {
    'name': name.trim(),
    'goal': goal.trim(),
    'start_date': startDate.trim(),
    'end_date': endDate.trim(),
    'capacity_points': capacityPoints,
    'status': status,
    'task_ids': taskIds,
  };
}

class ProjectSprint {
  const ProjectSprint({
    required this.id,
    required this.name,
    required this.goal,
    required this.startDate,
    required this.endDate,
    required this.capacityPoints,
    required this.status,
    required this.taskIds,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String goal;
  final String startDate;
  final String endDate;
  final int capacityPoints;
  final String status;
  final List<String> taskIds;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int? get daysRemaining {
    final end = DateTime.tryParse(endDate);
    if (end == null) return null;
    final diff = end.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  SprintDraft toDraft() => SprintDraft(
    name: name,
    goal: goal,
    startDate: startDate,
    endDate: endDate,
    capacityPoints: capacityPoints,
    status: status,
    taskIds: List<String>.from(taskIds),
  );

  factory ProjectSprint.fromJson(Map<String, dynamic> json) {
    final rawTaskIds = json['task_ids'];
    final taskIds = rawTaskIds is List<Object?>
        ? rawTaskIds.whereType<String>().toList(growable: false)
        : const <String>[];
    return ProjectSprint(
      id: _requiredString(json, 'sprint_id'),
      name: _requiredString(json, 'name'),
      goal: (json['goal'] as String?) ?? '',
      startDate: _requiredString(json, 'start_date'),
      endDate: _requiredString(json, 'end_date'),
      capacityPoints: _requiredInt(json, 'capacity_points'),
      status: _requiredString(json, 'status'),
      taskIds: taskIds,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid sprint response from backend.');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int) {
    throw const FormatException('Invalid sprint response from backend.');
  }
  return value;
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
