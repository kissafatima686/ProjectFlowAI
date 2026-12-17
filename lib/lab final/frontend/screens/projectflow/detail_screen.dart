part of '../projectflow_screens.dart';

class _DetailScreen extends StatelessWidget {
  const _DetailScreen({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final details = switch (title) {
      'Acceptance Criteria' => (
        'Define clear, testable conditions for every story.',
        [
          'Given a team member is viewing a project board',
          'When another teammate updates a task',
          'Then the task card updates within two seconds',
          'And the change author is displayed',
          'And the update persists after reconnecting',
        ],
      ),
      'Task Details' => (
        'Everything the team needs to complete this work.',
        [
          'Implement real-time task synchronization',
          'Add WebSocket event handling for task create, update, and delete actions.',
          'Create optimistic update strategy',
          'Handle connection recovery',
          'Add event conflict tests',
        ],
      ),
      'Notifications' => (
        'Stay current on the updates that need your attention.',
        [
          'AI detected a high-impact schedule risk',
          'You were assigned “Build offline sync engine”',
          'Sprint 24 ends in 6 days',
          'Maya mentioned you in a comment',
          'Customer Portal 2.0 health changed to At Risk',
        ],
      ),
      'Settings' => (
        'Configure your profile, workspace, and AI preferences.',
        [
          'Profile & account',
          'Workspace preferences',
          'Team permissions',
          'Notification preferences',
          'AI configuration',
          'Subscription & billing',
        ],
      ),
      'Report Generation' => (
        'Create polished, shareable reports from live project data.',
        [
          'Project Status Report',
          'Sprint Report',
          'Risk Report',
          'Team Performance Report',
          'Task Completion Report',
        ],
      ),
      _ => (
        'A focused workspace for your project workflow.',
        ['Overview', 'Current status', 'Recent activity'],
      ),
    };
    final rows = details.$2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: title,
          subtitle: details.$1,
          action: title == 'Report Generation' ? 'Generate report' : null,
          onAction: () => _toast(context, 'Report generated.'),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: wide ? 7 : 0,
                  child: _FlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Badge(
                          title == 'Notifications' ? '5 NEW' : 'PROJECTFLOW',
                        ),
                        const SizedBox(height: 14),
                        Text(
                          rows.first,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          details.$1,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 10,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        for (var index = 1; index < rows.length; index++)
                          _DetailRow(
                            text: rows[index],
                            subtitle: title == 'Settings'
                                ? 'Manage workspace configuration and controls.'
                                : 'Clear, actionable, and ready for your team.',
                            settings: title == 'Settings',
                          ),
                      ],
                    ),
                  ),
                ),
                if (wide) const SizedBox(width: 14),
                Expanded(flex: wide ? 3 : 0, child: const _AiSuggestionCard()),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.text,
    required this.subtitle,
    required this.settings,
  });

  final String text;
  final String subtitle;
  final bool settings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: _purple.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              settings ? Icons.settings_outlined : Icons.check,
              size: 15,
              color: const Color(0xFFA78BFA),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: _muted, size: 16),
        ],
      ),
    );
  }
}

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      gradient: const RadialGradient(
        center: Alignment.topRight,
        radius: 1.3,
        colors: [Color(0xFF292149), _card],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AiOrb(size: 42),
          SizedBox(height: 14),
          _Badge('AI SUGGESTION'),
          SizedBox(height: 12),
          Text(
            'Everything looks ready',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          Text(
            'ProjectFlow AI has reviewed this area and found no critical blockers.',
            style: TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          SizedBox(height: 16),
          _SecondaryButton(label: 'Apply suggestion', icon: Icons.auto_awesome),
        ],
      ),
    );
  }
}
