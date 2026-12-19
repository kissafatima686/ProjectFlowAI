part of '../projectflow_screens.dart';

class _AssistantScreen extends StatefulWidget {
  const _AssistantScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onSendMessage,
    required this.onSignInRequired,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<AssistantChatResponse> Function(AssistantChatRequest)
  onSendMessage;
  final VoidCallback onSignInRequired;

  @override
  State<_AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<_AssistantScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ProjectPlan> _projects = [];
  final List<AssistantMessage> _messages = [
    const AssistantMessage(
      role: 'assistant',
      content:
          'Hi! Select a project above to give me live context (tasks, sprints, risks, requirements), or ask any project management question.',
    ),
  ];

  String? _selectedProjectId;
  bool _sending = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _AssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String get _contextLabel {
    if (_selectedProjectId == null) return 'General workspace context';
    final match = _projects
        .where((p) => p.projectId == _selectedProjectId)
        .firstOrNull;
    return match?.brief.name ?? 'Selected project';
  }

  Future<void> _loadProjects() async {
    try {
      final projects = await widget.onLoadProjects();
      final eligible = projects
          .where((project) => project.projectId != null)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _projects
          ..clear()
          ..addAll(eligible);
        if (_selectedProjectId == null && eligible.isNotEmpty) {
          _selectedProjectId = eligible.first.projectId;
        }
      });
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
      }
    } on Exception {
      // Keep general chat usable even if projects failed to load.
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;

    final historySnapshot = List<AssistantMessage>.from(_messages);
    setState(() {
      _messages.add(AssistantMessage(role: 'user', content: text));
      _controller.clear();
      _sending = true;
      _errorMessage = null;
    });
    _scrollToBottom();

    try {
      final response = await widget.onSendMessage(
        AssistantChatRequest(
          message: text,
          projectId: _selectedProjectId,
          history: historySnapshot.length > 12
              ? historySnapshot.sublist(historySnapshot.length - 12)
              : historySnapshot,
        ),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          AssistantMessage(role: 'assistant', content: response.reply),
        );
      });
      _scrollToBottom();
    } on AssistantApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on Exception catch (error) {
      setState(() => _errorMessage = 'Assistant error: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _clearChat() {
    setState(() {
      _errorMessage = null;
      _messages
        ..clear()
        ..add(
          const AssistantMessage(
            role: 'assistant',
            content: 'Chat cleared. How can I help with your project?',
          ),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeader(
            title: 'ProjectFlow Assistant',
            subtitle: 'Ask AI about your projects, sprints, tasks, and risks.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to chat with ProjectFlow Assistant',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The assistant uses your saved projects, sprints, tasks, and risks to give tailored recommendations.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
                const SizedBox(height: 16),
                _GradientButton(
                  label: 'Sign in',
                  icon: Icons.login,
                  onPressed: widget.onSignInRequired,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return SizedBox(
      height: MediaQuery.sizeOf(context).height - 150,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: _FlowCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Container(
                  height: 68,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _border)),
                  ),
                  child: Row(
                    children: [
                      const _AiOrb(size: 38),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ProjectFlow Assistant',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              '● Online · Live project context enabled',
                              style: TextStyle(color: _muted, fontSize: 7),
                            ),
                          ],
                        ),
                      ),
                      if (_projects.isNotEmpty)
                        SizedBox(
                          width: 210,
                          child: DropdownButtonFormField<String?>(
                            initialValue: _selectedProjectId,
                            isExpanded: true,
                            dropdownColor: _card,
                            style: const TextStyle(fontSize: 9, color: _text),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: _surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(color: _border),
                              ),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('General (no project)'),
                              ),
                              for (final project in _projects)
                                DropdownMenuItem<String?>(
                                  value: project.projectId,
                                  child: Text(
                                    project.brief.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) =>
                                setState(() => _selectedProjectId = value),
                          ),
                        ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Clear chat',
                        onPressed: _sending ? null : _clearChat,
                        icon: const Icon(
                          Icons.delete_sweep_outlined,
                          color: _muted,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_errorMessage != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: _red.withValues(alpha: 0.14),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: _text, fontSize: 9),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    children: [
                      Center(child: _Badge(_contextLabel, color: _muted)),
                      const SizedBox(height: 16),
                      for (var i = 0; i < _messages.length; i++)
                        _ChatMessage(
                          isAi: _messages[i].isAssistant,
                          text: _messages[i].content,
                          isLast: i == _messages.length - 1,
                        ),
                      if (_sending)
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Analyzing project context...',
                                  style: TextStyle(color: _muted, fontSize: 9),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final prompt in [
                        'Analyze project progress',
                        'Identify top risks and mitigations',
                        'Suggest next sprint priorities',
                        'Summarize current sprint',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(
                              prompt,
                              style: const TextStyle(fontSize: 8),
                            ),
                            onPressed: _sending ? null : () => _send(prompt),
                            backgroundColor: _surface,
                            side: const BorderSide(color: _border),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          enabled: !_sending,
                          minLines: 1,
                          maxLines: 3,
                          onSubmitted: (_) => _send(),
                          style: const TextStyle(fontSize: 10),
                          decoration: const InputDecoration(
                            hintText: 'Ask anything about your projects...',
                            hintStyle: TextStyle(color: _muted, fontSize: 9),
                            isDense: true,
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _send,
                        icon: const Icon(Icons.send, size: 15),
                        style: IconButton.styleFrom(
                          backgroundColor: _purple,
                          minimumSize: const Size(32, 32),
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'AI can make mistakes. Review important project decisions.',
                    style: TextStyle(color: Color(0xFF536077), fontSize: 6),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatMessage extends StatelessWidget {
  const _ChatMessage({
    required this.isAi,
    required this.text,
    required this.isLast,
  });

  final bool isAi;
  final String text;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isAi ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 620),
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isAi ? const Color(0xFF1A1F36) : const Color(0xFF5542A2),
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: SelectableText(
          text,
          style: const TextStyle(fontSize: 10, height: 1.6),
        ),
      ),
    );
  }
}
