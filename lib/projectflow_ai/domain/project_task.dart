class TaskDraft {
  const TaskDraft({
    required this.title,
    this.description = '',
    this.status = 'To Do',
    this.priority = 'Medium',
    this.assignee,
    this.dueDate,
    this.storyPoints = 3,
  });

  final String title;
  final String description;
  final String status;
  final String priority;
  final String? assignee;
  final String? dueDate;
  final int storyPoints;

  TaskDraft copyWith({
    String? title,
    String? description,
    String? status,
    String? priority,
    String? assignee,
    String? dueDate,
    int? storyPoints,
  }) => TaskDraft(
    title: title ?? this.title,
    description: description ?? this.description,
    status: status ?? this.status,
    priority: priority ?? this.priority,
    assignee: assignee ?? this.assignee,
    dueDate: dueDate ?? this.dueDate,
    storyPoints: storyPoints ?? this.storyPoints,
  );

  Map<String, Object?> toJson() => {
    'title': title.trim(),
    'description': description.trim(),
    'status': status,
    'priority': priority,
    if (assignee != null && assignee!.trim().isNotEmpty)
      'assignee': assignee!.trim(),
    if (dueDate != null && dueDate!.trim().isNotEmpty)
      'due_date': dueDate!.trim(),
    'story_points': storyPoints,
  };
}

class ProjectTask {
  const ProjectTask({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.storyPoints,
    this.assignee,
    this.dueDate,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final String priority;
  final int storyPoints;
  final String? assignee;
  final String? dueDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get assigneeInitials {
    final raw = (assignee ?? '').trim();
    if (raw.isEmpty) return '--';
    final parts = raw.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return raw.substring(0, raw.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  TaskDraft toDraft() => TaskDraft(
    title: title,
    description: description,
    status: status,
    priority: priority,
    assignee: assignee,
    dueDate: dueDate,
    storyPoints: storyPoints,
  );

  factory ProjectTask.fromJson(Map<String, dynamic> json) => ProjectTask(
    id: _requiredString(json, 'task_id'),
    title: _requiredString(json, 'title'),
    description: (json['description'] as String?) ?? '',
    status: _requiredString(json, 'status'),
    priority: _requiredString(json, 'priority'),
    storyPoints: _requiredInt(json, 'story_points'),
    assignee: json['assignee'] as String?,
    dueDate: json['due_date'] as String?,
    createdAt: _parseDate(json['created_at']),
    updatedAt: _parseDate(json['updated_at']),
  );
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid task response from backend.');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int) {
    throw const FormatException('Invalid task response from backend.');
  }
  return value;
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
