class AssistantMessage {
  const AssistantMessage({required this.role, required this.content});

  final String role;
  final String content;

  bool get isAssistant => role == 'assistant';

  Map<String, Object?> toJson() => {
    'role': role,
    'content': content.trim(),
  };
}

class AssistantChatRequest {
  const AssistantChatRequest({
    required this.message,
    this.projectId,
    this.history = const [],
  });

  final String message;
  final String? projectId;
  final List<AssistantMessage> history;

  Map<String, Object?> toJson() => {
    'message': message.trim(),
    if (projectId != null && projectId!.trim().isNotEmpty)
      'project_id': projectId!.trim(),
    'history': [for (final item in history) item.toJson()],
  };
}

class AssistantChatResponse {
  const AssistantChatResponse({
    required this.reply,
    this.projectId,
    this.projectName,
  });

  final String reply;
  final String? projectId;
  final String? projectName;

  factory AssistantChatResponse.fromJson(Map<String, dynamic> json) {
    final reply = json['reply'];
    if (reply is! String) {
      throw const FormatException('Invalid assistant response from backend.');
    }
    return AssistantChatResponse(
      reply: reply,
      projectId: json['project_id'] as String?,
      projectName: json['project_name'] as String?,
    );
  }
}
