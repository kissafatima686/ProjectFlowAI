part of '../projectflow_screens.dart';

class _AnalyticsScreen extends StatelessWidget {
  const _AnalyticsScreen({this.sprint = false});

  final bool sprint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: sprint ? 'Sprint 24 Report' : 'Project Analytics',
          subtitle: sprint
              ? 'A clear view of outcomes, velocity, and opportunities to improve.'
              : 'Understand delivery performance and turn project data into action.',
          action: sprint ? 'Export report' : 'Generate report',
        ),
        const SizedBox(height: 18),
        _StatsRow(
          items: [
            _MetricData(
              sprint ? 'Sprint completion' : 'Project completion',
              sprint ? '82%' : '74%',
              '+8.4%',
              Icons.bar_chart,
              _purple,
            ),
            const _MetricData(
              'Team productivity',
              '91%',
              '+6.2%',
              Icons.people_outline,
              _green,
            ),
            const _MetricData(
              'Avg. velocity',
              '54',
              '+4 points',
              Icons.sync,
              _cyan,
            ),
            const _MetricData(
              'Health score',
              '86',
              'Excellent',
              Icons.shield_outlined,
              _amber,
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final wide = width >= 850;
            final half = (width - 14) / 2;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: wide ? half + 7 : width,
                  child: const _CompletionTrendCard(),
                ),
                SizedBox(
                  width: wide ? half - 7 : width,
                  child: const _InsightCard(),
                ),
                SizedBox(
                  width: wide ? half : width,
                  child: const _VelocityCard(),
                ),
                SizedBox(
                  width: wide ? half : width,
                  child: const _WorkloadCard(),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CompletionTrendCard extends StatelessWidget {
  const _CompletionTrendCard();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(
            title: 'Completion trend',
            subtitle: 'Planned vs completed tasks',
          ),
          const SizedBox(height: 16),
          const SizedBox(height: 200, child: _BarChart()),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: _purple, label: 'Planned'),
              SizedBox(width: 16),
              _LegendDot(color: _cyan, label: 'Completed'),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart();

  @override
  Widget build(BuildContext context) {
    const planned = [42, 58, 48, 70, 62, 83, 76, 91, 68, 88, 82, 96];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final value in planned)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: value / 100,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: _purple,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: (value - 16).clamp(15, 100) / 100,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _cyan.withValues(alpha: 0.65),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard();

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
          Text(
            'AI performance insight',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          Text(
            'Your team completes 23% more work when sprint capacity stays below 85%. The next sprint is currently at 70%.',
            style: TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          SizedBox(height: 14),
          _Badge('Healthy capacity', color: _green),
        ],
      ),
    );
  }
}

class _VelocityCard extends StatelessWidget {
  const _VelocityCard();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Velocity',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 14),
          Row(
            children: [
              Text(
                '54',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              SizedBox(width: 9),
              _Badge('+8.2%', color: _green),
            ],
          ),
          SizedBox(height: 10),
          SizedBox(height: 80, child: _SimpleLineChart(color: _cyan)),
        ],
      ),
    );
  }
}

class _WorkloadCard extends StatelessWidget {
  const _WorkloadCard();

  static const _teams = [
    ('Engineering', 42, _purple),
    ('Design', 24, _cyan),
    ('Product', 19, _green),
    ('QA', 15, _amber),
  ];

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Workload distribution',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          for (final team in _teams)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          team.$1,
                          style: const TextStyle(color: _muted, fontSize: 8),
                        ),
                      ),
                      Text('${team.$2}%', style: const TextStyle(fontSize: 8)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _Progress(value: team.$2 / 100, color: team.$3),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
