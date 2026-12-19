class UserStoryGenerateRequest {
  const UserStoryGenerateRequest({
    required this.userRole,
    required this.functionality,
    this.requirementId,
  });

  final String? requirementId;
  final String userRole;
  final String functionality;

  Map<String, Object?> toJson() => {
    if (requirementId != null && requirementId!.trim().isNotEmpty)
      'requirement_id': requirementId!.trim(),
    'user_role': userRole.trim(),
    'functionality': functionality.trim(),
  };
}

class UserStoryDraft {
  const UserStoryDraft({
    required this.title,
    required this.persona,
    required this.want,
    required this.benefit,
    required this.priority,
    required this.storyPoints,
    required this.acceptanceCriteria,
    this.requirementId,
    this.status = 'Draft',
  });

  final String title;
  final String persona;
  final String want;
  final String benefit;
  final String priority;
  final int storyPoints;
  final List<String> acceptanceCriteria;
  final String? requirementId;
  final String status;

  UserStoryDraft copyWith({
    String? title,
    String? persona,
    String? want,
    String? benefit,
    String? priority,
    int? storyPoints,
    List<String>? acceptanceCriteria,
    String? requirementId,
    String? status,
  }) => UserStoryDraft(
    title: title ?? this.title,
    persona: persona ?? this.persona,
    want: want ?? this.want,
    benefit: benefit ?? this.benefit,
    priority: priority ?? this.priority,
    storyPoints: storyPoints ?? this.storyPoints,
    acceptanceCriteria: acceptanceCriteria ?? this.acceptanceCriteria,
    requirementId: requirementId ?? this.requirementId,
    status: status ?? this.status,
  );

  Map<String, Object?> toJson() => {
    'title': title.trim(),
    'persona': persona.trim(),
    'want': want.trim(),
    'benefit': benefit.trim(),
    'priority': priority,
    'story_points': storyPoints,
    'acceptance_criteria': acceptanceCriteria,
    if (requirementId != null && requirementId!.trim().isNotEmpty)
      'requirement_id': requirementId!.trim(),
    'status': status,
  };

  factory UserStoryDraft.fromJson(Map<String, dynamic> json) => UserStoryDraft(
    title: _requiredString(json, 'title'),
    persona: _requiredString(json, 'persona'),
    want: _requiredString(json, 'want'),
    benefit: _requiredString(json, 'benefit'),
    priority: _requiredString(json, 'priority'),
    storyPoints: _requiredInt(json, 'story_points'),
    acceptanceCriteria: _requiredStringList(json, 'acceptance_criteria'),
    requirementId: json['requirement_id'] as String?,
    status: (json['status'] as String?) ?? 'Draft',
  );
}

class UserStory {
  const UserStory({
    required this.id,
    required this.title,
    required this.persona,
    required this.want,
    required this.benefit,
    required this.priority,
    required this.storyPoints,
    required this.acceptanceCriteria,
    required this.status,
    this.requirementId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String persona;
  final String want;
  final String benefit;
  final String priority;
  final int storyPoints;
  final List<String> acceptanceCriteria;
  final String status;
  final String? requirementId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  UserStoryDraft toDraft() => UserStoryDraft(
    title: title,
    persona: persona,
    want: want,
    benefit: benefit,
    priority: priority,
    storyPoints: storyPoints,
    acceptanceCriteria: List<String>.from(acceptanceCriteria),
    requirementId: requirementId,
    status: status,
  );

  factory UserStory.fromJson(Map<String, dynamic> json) => UserStory(
    id: _requiredString(json, 'story_id'),
    title: _requiredString(json, 'title'),
    persona: _requiredString(json, 'persona'),
    want: _requiredString(json, 'want'),
    benefit: _requiredString(json, 'benefit'),
    priority: _requiredString(json, 'priority'),
    storyPoints: _requiredInt(json, 'story_points'),
    acceptanceCriteria: _requiredStringList(json, 'acceptance_criteria'),
    status: _requiredString(json, 'status'),
    requirementId: json['requirement_id'] as String?,
    createdAt: _parseDate(json['created_at']),
    updatedAt: _parseDate(json['updated_at']),
  );
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid user story response from backend.');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int) {
    throw const FormatException('Invalid user story response from backend.');
  }
  return value;
}

List<String> _requiredStringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List<Object?> || value.any((item) => item is! String)) {
    throw const FormatException('Invalid user story response from backend.');
  }
  return value.cast<String>();
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
