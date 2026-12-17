part of '../projectflow_screens.dart';

class _SprintPlanningScreen extends StatelessWidget {
  const _SprintPlanningScreen();

  static const _backlog = [
    _TaskItem(
      'Set up authentication flow',
      'Mobile App',
      'High',
      'May 24',
      'SK',
      5,
    ),
    _TaskItem(
      'Create onboarding screens',
      'Mobile App',
      'Medium',
      'May 26',
      'MR',
      3,
    ),
    _TaskItem(
      'Implement push notifications',
      'Mobile App',
      'High',
      'May 28',
      'DM',
      8,
    ),
    _TaskItem(
      'Build offline sync engine',
      'Platform',
      'Critical',
      'Jun 02',
      'AT',
      13,
    ),
    _TaskItem(
      'QA accessibility flows',
      'Mobile App',
      'Medium',
      'Jun 04',
      'SK',
      3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Sprint Planning',
          subtitle: 'Balance team capacity and commit to the right work.',
          action: 'Start sprint',
          onAction: () => _toast(context, 'Sprint 25 started.'),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 950;
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: wide ? 7 : 0,
                  child: _FlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _CardHeading(
                          title: 'Product backlog',
                          subtitle: '24 tasks · 86 story points',
                        ),
                        for (var index = 0; index < _backlog.length; index++)
                          _BacklogRow(task: _backlog[index], index: index),
                      ],
                    ),
                  ),
                ),
                if (wide) const SizedBox(width: 14),
                Expanded(flex: wide ? 3 : 0, child: const _CapacityPanel()),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BacklogRow extends StatelessWidget {
  const _BacklogRow({required this.task, required this.index});

  final _TaskItem task;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.drag_indicator, color: _muted, size: 16),
          Checkbox(
            value: index < 2,
            onChanged: (_) {},
            activeColor: _purple,
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  task.project,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ),
          _Badge(
            task.priority,
            color: task.priority == 'Critical' ? _red : _amber,
          ),
          const SizedBox(width: 8),
          _Avatar(initials: task.owner, size: 23),
          const SizedBox(width: 8),
          Text('${task.points} pts', style: const TextStyle(fontSize: 7)),
        ],
      ),
    );
  }
}

class _CapacityPanel extends StatelessWidget {
  const _CapacityPanel();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Eyebrow('SPRINT 25'),
          const SizedBox(height: 8),
          const Text(
            'Launch readiness',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          const Text(
            'May 28 – June 11 · 2 weeks',
            style: TextStyle(color: _muted, fontSize: 8),
          ),
          const _LabeledField(
            label: 'SPRINT GOAL',
            maxLines: 3,
            initialValue: 'Complete the critical mobile experience and prepare a stable internal beta.',
          ),
          const SizedBox(height: 18),
          const Center(
            child: Column(
              children: [
                Text(
                  '42',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                ),
                Text(
                  'of 60 points',
                  style: TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _Progress(value: 0.7),
          const SizedBox(height: 7),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Team capacity',
                style: TextStyle(color: _muted, fontSize: 8),
              ),
              Text('70%', style: TextStyle(fontSize: 8)),
            ],
          ),
          const SizedBox(height: 14),
          const _GradientButton(label: 'Start sprint'),
        ],
      ),
    );
  }
}
