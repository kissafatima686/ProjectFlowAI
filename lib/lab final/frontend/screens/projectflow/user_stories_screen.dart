part of '../projectflow_screens.dart';

class _UserStoriesScreen extends StatefulWidget {
  const _UserStoriesScreen();

  @override
  State<_UserStoriesScreen> createState() => _UserStoriesScreenState();
}

class _UserStoriesScreenState extends State<_UserStoriesScreen> {
  bool _generated = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PageHeader(
          title: 'User Story Generator',
          subtitle:
              'Transform requirements into clear, testable stories with AI.',
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: wide ? 8 : 0,
                  child: _FlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _AiHeading(
                          title: 'Generate a user story',
                          subtitle:
                              'Provide context and let AI shape the narrative.',
                        ),
                        const _LabeledDropdown(
                          label: 'LINKED REQUIREMENT',
                          value: 'REQ-021 · Real-time task synchronization',
                          options: ['REQ-021 · Real-time task synchronization'],
                        ),
                        const _LabeledDropdown(
                          label: 'USER ROLE',
                          value: 'Project team member',
                          options: ['Project team member', 'Project manager'],
                        ),
                        const _LabeledField(
                          label: 'FUNCTIONALITY',
                          maxLines: 5,
                          initialValue: 'Users should see task changes from teammates instantly without manually refreshing their board.',
                        ),
                        const SizedBox(height: 16),
                        _GradientButton(
                          label: 'Generate user story',
                          icon: Icons.auto_awesome,
                          onPressed: () => setState(() => _generated = true),
                        ),
                      ],
                    ),
                  ),
                ),
                if (wide) const SizedBox(width: 15),
                Expanded(
                  flex: wide ? 12 : 0,
                  child: _GeneratedStoryCard(
                    visible: _generated,
                    onRegenerate: () => setState(() => _generated = true),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _GeneratedStoryCard extends StatelessWidget {
  const _GeneratedStoryCard({
    required this.visible,
    required this.onRegenerate,
  });

  final bool visible;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Badge('AI GENERATED'),
          const SizedBox(height: 10),
          const Text(
            'Real-time collaboration updates',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          const Text.rich(
            TextSpan(
              style: TextStyle(color: _text, fontSize: 13, height: 1.7),
              children: [
                TextSpan(text: '“As a '),
                TextSpan(
                  text: 'project team member',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ', I want to '),
                TextSpan(
                  text: 'see task changes in real time',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ', so that '),
                TextSpan(
                  text: 'I can stay aligned without refreshing the board.',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: '”'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _Fact('PRIORITY', 'High'),
              _Fact('STORY POINTS', '5 points'),
              _Fact('STATUS', 'Draft'),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Acceptance criteria',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          for (final criterion in [
            'Updates appear within two seconds of a change',
            'Changed tasks show a subtle visual indicator',
            'Users can see who made the latest change',
            'Connection interruptions recover automatically',
          ])
            Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                value: true,
                onChanged: (_) {},
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: _purple,
                title: Text(criterion, style: const TextStyle(fontSize: 8)),
              ),
            ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 7,
            runSpacing: 7,
            children: [
              const _SecondaryButton(label: 'Edit'),
              _SecondaryButton(
                label: 'Regenerate',
                icon: Icons.sync,
                onPressed: onRegenerate,
              ),
              const _GradientButton(label: 'Approve & save', icon: Icons.check),
            ],
          ),
          if (!visible) const SizedBox.shrink(),
        ],
      ),
    );
  }
}
