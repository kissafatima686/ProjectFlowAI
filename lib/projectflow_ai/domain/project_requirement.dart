class ProjectRequirement {
  const ProjectRequirement({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.priority,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String type;
  final String priority;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ProjectRequirement.fromJson(Map<String, dynamic> json) {
    return ProjectRequirement(
      id: _stringField(json, 'requirement_id'),
      title: _stringField(json, 'title'),
      description: _stringField(json, 'description'),
      type: _stringField(json, 'requirement_type'),
      priority: _stringField(json, 'priority'),
      status: _stringField(json, 'status'),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }
}

class RequirementDraft {
  const RequirementDraft({
    required this.title,
    required this.description,
    required this.type,
    required this.priority,
    this.status = 'Draft',
  });

  final String title;
  final String description;
  final String type;
  final String priority;
  final String status;

  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'requirement_type': type,
    'priority': priority,
    'status': status,
  };

  factory RequirementDraft.fromJson(Map<String, dynamic> json) {
    return RequirementDraft(
      title: _stringField(json, 'title'),
      description: _stringField(json, 'description'),
      type: _stringField(json, 'requirement_type'),
      priority: _stringField(json, 'priority'),
    );
  }
}

String _stringField(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid requirement response from backend.');
  }
  return value;
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
