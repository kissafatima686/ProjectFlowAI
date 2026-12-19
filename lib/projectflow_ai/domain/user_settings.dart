class UserSettings {
  const UserSettings({
    required this.email,
    required this.fullName,
    required this.workspaceName,
    required this.organizationName,
    required this.role,
    required this.emailNotifications,
    required this.riskAlerts,
    required this.sprintReminders,
    required this.aiAutoSuggestions,
    required this.defaultDeliveryApproach,
  });

  final String email;
  final String fullName;
  final String workspaceName;
  final String organizationName;
  final String role;
  final bool emailNotifications;
  final bool riskAlerts;
  final bool sprintReminders;
  final bool aiAutoSuggestions;
  final String defaultDeliveryApproach;

  UserSettings copyWith({
    String? email,
    String? fullName,
    String? workspaceName,
    String? organizationName,
    String? role,
    bool? emailNotifications,
    bool? riskAlerts,
    bool? sprintReminders,
    bool? aiAutoSuggestions,
    String? defaultDeliveryApproach,
  }) => UserSettings(
    email: email ?? this.email,
    fullName: fullName ?? this.fullName,
    workspaceName: workspaceName ?? this.workspaceName,
    organizationName: organizationName ?? this.organizationName,
    role: role ?? this.role,
    emailNotifications: emailNotifications ?? this.emailNotifications,
    riskAlerts: riskAlerts ?? this.riskAlerts,
    sprintReminders: sprintReminders ?? this.sprintReminders,
    aiAutoSuggestions: aiAutoSuggestions ?? this.aiAutoSuggestions,
    defaultDeliveryApproach:
        defaultDeliveryApproach ?? this.defaultDeliveryApproach,
  );

  Map<String, Object?> toUpdateJson() => {
    'full_name': fullName.trim(),
    'workspace_name': workspaceName.trim(),
    'organization_name': organizationName.trim(),
    'role': role,
    'email_notifications': emailNotifications,
    'risk_alerts': riskAlerts,
    'sprint_reminders': sprintReminders,
    'ai_auto_suggestions': aiAutoSuggestions,
    'default_delivery_approach': defaultDeliveryApproach,
  };

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
    email: (json['email'] as String?) ?? '',
    fullName: _requiredString(json, 'full_name'),
    workspaceName: _requiredString(json, 'workspace_name'),
    organizationName: (json['organization_name'] as String?) ?? '',
    role: _requiredString(json, 'role'),
    emailNotifications: _requiredBool(json, 'email_notifications'),
    riskAlerts: _requiredBool(json, 'risk_alerts'),
    sprintReminders: _requiredBool(json, 'sprint_reminders'),
    aiAutoSuggestions: _requiredBool(json, 'ai_auto_suggestions'),
    defaultDeliveryApproach: _requiredString(json, 'default_delivery_approach'),
  );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.severity,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String category;
  final String severity;
  final bool read;
  final String createdAt;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    title: title,
    body: body,
    category: category,
    severity: severity,
    read: read ?? this.read,
    createdAt: createdAt,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: _requiredString(json, 'notification_id'),
        title: _requiredString(json, 'title'),
        body: (json['body'] as String?) ?? '',
        category: _requiredString(json, 'category'),
        severity: _requiredString(json, 'severity'),
        read: _requiredBool(json, 'read'),
        createdAt: (json['created_at'] as String?) ?? '',
      );
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw const FormatException('Invalid settings response from backend.');
  }
  return value;
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw const FormatException('Invalid settings response from backend.');
  }
  return value;
}
