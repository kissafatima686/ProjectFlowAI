part of '../projectflow_screens.dart';

class _SprintScreen extends StatelessWidget {
  const _SprintScreen({required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Sprint Dashboard',
          subtitle: 'Keep the team aligned on Sprint 24 — Core Experience.',
          action: 'Plan next sprint',
          onAction: () => onNavigate('Sprint Planning'),
        ),
        const SizedBox(height: 18),
        _FlowCard(
          padding: const EdgeInsets.all(22),
          gradient: const LinearGradient(colors: [Color(0xFF282044), _surface]),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 600;
              const info = _SprintOverview();
              const progress = _SprintProgress();
              return stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [info, SizedBox(height: 18), progress],
                    )
                  : Row(
                      children: [
                        const Expanded(child: info),
                        progress,
                      ],
                    );
            },
          ),
        ),
        const SizedBox(height: 14),
        const _StatsRow(
          items: [
            _MetricData(
              'Story points',
              '41/60',
              '19 remaining',
              Icons.auto_awesome,
              _purple,
            ),
            _MetricData(
              'Completed tasks',
              '28',
              '+12 this week',
              Icons.check_circle_outline,
              _green,
            ),
            _MetricData('In progress', '09', '3 blocked', Icons.sync, _cyan),
            _MetricData(
              'Team velocity',
              '52',
              '+8.3%',
              Icons.bar_chart,
              _amber,
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: _BurndownCard()),
                  const SizedBox(width: 14),
                  Expanded(child: _TeamCapacityCard()),
                ],
              );
            }
            return Column(
              children: [
                _BurndownCard(),
                const SizedBox(height: 14),
                _TeamCapacityCard(),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SprintOverview extends StatelessWidget {
  const _SprintOverview();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        _Badge('ACTIVE SPRINT', color: _green),
        SizedBox(height: 10),
        Text(
          'Core Experience',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 7),
        Text(
          'Deliver the essential mobile task workflows and real-time collaboration foundation.',
          style: TextStyle(color: _muted, fontSize: 9, height: 1.5),
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 13, color: _muted),
            SizedBox(width: 5),
            Text(
              'May 13 – May 27',
              style: TextStyle(color: _muted, fontSize: 8),
            ),
            SizedBox(width: 14),
            Icon(Icons.schedule, size: 13, color: _muted),
            SizedBox(width: 5),
            Text(
              '6 days remaining',
              style: TextStyle(color: _muted, fontSize: 8),
            ),
          ],
        ),
      ],
    );
  }
}

class _SprintProgress extends StatelessWidget {
  const _SprintProgress();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 116,
      height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const SizedBox.expand(
            child: CircularProgressIndicator(
              value: 0.68,
              strokeWidth: 9,
              backgroundColor: Color(0xFF252A43),
              valueColor: AlwaysStoppedAnimation(_purple),
            ),
          ),
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '68%',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              Text('completed', style: TextStyle(color: _muted, fontSize: 8)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BurndownCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _CardHeading(
            title: 'Sprint burndown',
            subtitle: 'Actual progress vs ideal trajectory',
          ),
          SizedBox(height: 18),
          SizedBox(height: 170, child: _SimpleLineChart(color: _cyan)),
        ],
      ),
    );
  }
}

class _TeamCapacityCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const members = [
      ('Sarah Kim', 84, _purple),
      ('David Morgan', 72, _cyan),
      ('Maya Rao', 91, Color(0xFFEC4899)),
      ('Alex Turner', 66, _green),
    ];
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Team capacity',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  _Avatar(name: member.$1, color: member.$3, size: 25),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(member.$1, style: const TextStyle(fontSize: 8)),
                        const SizedBox(height: 5),
                        _Progress(value: member.$2 / 100, color: member.$3),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${member.$2}%', style: const TextStyle(fontSize: 8)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
