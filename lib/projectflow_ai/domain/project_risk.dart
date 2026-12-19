class RiskDraft {
  const RiskDraft({
    required this.title,
    required this.description,
    required this.probability,
    required this.impact,
    required this.severity,
    required this.owner,
    this.mitigation = '',
    this.status = 'Open',
  });

  final String title;
  final String description;
  final String probability;
  final String impact;
  final String severity;
  final String owner;
  final String mitigation;
  final String status;

  Map<String, Object?> toJson() => {
    'title': title.trim(),
    'description': description.trim(),
    'probability': probability,
    'impact': impact,
    'severity': severity,
    'owner': owner.trim(),
    'mitigation': mitigation.trim(),
    'status': status,
  };

  factory RiskDraft.fromJson(Map<String, dynamic> json) => RiskDraft(
    title: _requiredString(json, 'title'),
    description: _requiredString(json, 'description'),
    probability: _requiredString(json, 'probability'),
    impact: _requiredString(json, 'impact'),
    severity: _requiredString(json, 'severity'),
    owner: _requiredString(json, 'owner'),
    mitigation: (json['mitigation'] as String?) ?? '',
    status: (json['status'] as String?) ?? 'Open',
  );
}

class RiskAnalysisResult {
  const RiskAnalysisResult({
    required this.recommendationTitle,
    required this.recommendationSummary,
    required this.risks,
  });

  final String recommendationTitle;
  final String recommendationSummary;
  final List<RiskDraft> risks;

  factory RiskAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawRisks = json['risks'];
    if (rawRisks is! List<Object?> ||
        rawRisks.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('Invalid AI risk analysis response.');
    }
    return RiskAnalysisResult(
      recommendationTitle: _requiredString(json, 'recommendation_title'),
      recommendationSummary: _requiredString(json, 'recommendation_summary'),
      risks: rawRisks
          .map((item) => RiskDraft.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class ProjectRisk {
  const ProjectRisk({
    required this.id,
    required this.title,
    required this.description,
    required this.probability,
    required this.impact,
    required this.severity,
    required this.owner,
    required this.mitigation,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String probability;
  final String impact;
  final String severity;
  final String owner;
  final String mitigation;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  RiskDraft toDraft() => RiskDraft(
    title: title,
    description: description,
    probability: probability,
    impact: impact,
    severity: severity,
    owner: owner,
    mitigation: mitigation,
    status: status,
  );

  factory ProjectRisk.fromJson(Map<String, dynamic> json) => ProjectRisk(
    id: _requiredString(json, 'risk_id'),
    title: _requiredString(json, 'title'),
    description: _requiredString(json, 'description'),
    probability: _requiredString(json, 'probability'),
    impact: _requiredString(json, 'impact'),
    severity: _requiredString(json, 'severity'),
    owner: _requiredString(json, 'owner'),
    mitigation: (json['mitigation'] as String?) ?? '',
    status: _requiredString(json, 'status'),
    createdAt: _parseDate(json['created_at']),
    updatedAt: _parseDate(json['updated_at']),
  );
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid risk response from backend.');
  }
  return value;
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
