part of '../projectflow_screens.dart';

class _AssistantScreen extends StatefulWidget {
  const _AssistantScreen();

  @override
  State<_AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<_AssistantScreen> {
  final _controller = TextEditingController();
  final List<(bool, String)> _messages = [
    (
      true,
      'Good morning, Alex. I’ve analyzed ProjectFlow Mobile App. Sprint progress is healthy, but the offline sync task may affect the launch date. How can I help?',
    ),
    (
      false,
      'Summarize our current sprint and recommend the most important next action.',
    ),
    (
      true,
      'Sprint 24 is 68% complete with 6 days remaining. 41 of 60 story points are done. The team is on pace, but 3 tasks are blocked.\n\nMy recommendation: run a 90-minute architecture spike for offline sync today. Resolving this dependency could protect 11 downstream tasks.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final message = _controller.text.trim();
    if (message.isEmpty) return;
    setState(() {
      _messages
        ..add((false, message))
        ..add((
          true,
          'I’m analyzing your project context now. I’ll turn that into a clear recommendation with owners and next steps.',
        ));
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height - 150,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: _FlowCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Container(
                  height: 65,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _border)),
                  ),
                  child: const Row(
                    children: [
                      _AiOrb(size: 38),
                      SizedBox(width: 10),
                      Expanded(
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
                              '● Online · Project context enabled',
                              style: TextStyle(color: _muted, fontSize: 7),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.more_horiz, color: _muted),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    children: [
                      const Center(
                        child: _Badge('ProjectFlow Mobile App', color: _muted),
                      ),
                      const SizedBox(height: 16),
                      for (var i = 0; i < _messages.length; i++)
                        _ChatMessage(
                          isAi: _messages[i].$1,
                          text: _messages[i].$2,
                          isLast: i == _messages.length - 1,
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
                        'Identify risks',
                        'Generate tasks',
                        'Summarize sprint',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(
                              prompt,
                              style: const TextStyle(fontSize: 8),
                            ),
                            onPressed: () =>
                                setState(() => _controller.text = prompt),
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
                      const Icon(Icons.attach_file, color: _muted, size: 17),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controller,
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
                      const Icon(Icons.mic_none, color: _muted, size: 17),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _send,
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
        child: Text(text, style: const TextStyle(fontSize: 9, height: 1.65)),
      ),
    );
  }
}
