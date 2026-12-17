part of '../projectflow_screens.dart';

class _RiskScreen extends StatelessWidget {
  const _RiskScreen({this.detection = false});

  final bool detection;

  static const _risks = [
    _RiskItem(
      'Offline sync complexity',
      'Data conflicts could impact reliability',
      'High',
      'High',
      'Critical',
      'Engineering',
    ),
    _RiskItem(
      'App store approval delay',
      'Review process may affect launch date',
      'Medium',
      'High',
      'High',
      'Product',
    ),
    _RiskItem(
      'Limited QA capacity',
      'Current capacity is below sprint need',
      'High',
      'Medium',
      'High',
      'QA',
    ),
    _RiskItem(
      'Third-party API limits',
      'Rate limits may affect notifications',
      'Low',
      'Medium',
      'Low',
      'Platform',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: detection ? 'AI Risk Detection' : 'Risk Analysis',
          subtitle: detection
              ? 'AI has analyzed scope, schedule, dependencies, and team capacity.'
              : 'Monitor exposure and act before risks impact delivery.',
          action: detection ? 'Analyze project' : 'Add risk',
        ),
        const SizedBox(height: 20),
        _StatsRow(
          items: [
            const _MetricData(
              'Total risks',
              '18',
              '+3 this week',
              Icons.shield_outlined,
              _purple,
            ),
            const _MetricData(
              'Critical',
              '03',
              'Needs action',
              Icons.notifications_none,
              _red,
            ),
            const _MetricData(
              'High risk',
              '05',
              '2 mitigated',
              Icons.bar_chart,
              _amber,
            ),
            const _MetricData(
              'Resolved',
              '24',
              '+6 this month',
              Icons.check_circle_outline,
              _green,
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 780;
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: wide ? 15 : 0, child: const _RiskMatrixCard()),
                if (wide) const SizedBox(width: 14),
                Expanded(
                  flex: wide ? 8 : 0,
                  child: _RiskRecommendation(detection: detection),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        _RiskTable(risks: _risks),
      ],
    );
  }
}

class _RiskMatrixCard extends StatelessWidget {
  const _RiskMatrixCard();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(
            title: 'Risk severity matrix',
            subtitle: 'Probability × business impact',
          ),
          const SizedBox(height: 16),
          Center(
            child: Column(
              children: [
                for (var y = 0; y < 5; y++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var x = 0; x < 5; x++)
                        Container(
                          width: 46,
                          height: 34,
                          margin: const EdgeInsets.all(2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: [
                              _green.withValues(alpha: 0.18),
                              const Color(0xFF84CC16).withValues(alpha: 0.18),
                              _amber.withValues(alpha: 0.18),
                              const Color(0xFFF97316).withValues(alpha: 0.2),
                              _red.withValues(alpha: 0.22),
                            ][(x + y) ~/ 2],
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: (x + y) % 3 == 0
                              ? CircleAvatar(
                                  radius: 9,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.16,
                                  ),
                                  child: Text(
                                    '${(x + y) % 4 + 1}',
                                    style: const TextStyle(fontSize: 7),
                                  ),
                                )
                              : null,
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                const _Eyebrow('BUSINESS IMPACT'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskRecommendation extends StatelessWidget {
  const _RiskRecommendation({required this.detection});

  final bool detection;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      gradient: const RadialGradient(
        center: Alignment.topRight,
        radius: 1.3,
        colors: [Color(0xFF292149), _card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _AiOrb(size: 42),
          const SizedBox(height: 12),
          const _Badge('AI RECOMMENDATION'),
          const SizedBox(height: 12),
          Text(
            detection
                ? 'Address sync complexity first'
                : 'Address sync complexity first',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 9),
          const Text(
            'The offline sync engine sits on the critical path and has the highest downstream impact. Schedule an architecture spike this sprint.',
            style: TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          const SizedBox(height: 14),
          const _SecondaryButton(label: 'Generate mitigation plan'),
        ],
      ),
    );
  }
}

class _RiskTable extends StatelessWidget {
  const _RiskTable({required this.risks});

  final List<_RiskItem> risks;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(
            title: 'Identified risks',
            subtitle: 'Prioritized by AI-computed severity',
            trailing: _SecondaryButton(
              label: 'Filter',
              icon: Icons.filter_list,
            ),
          ),
          const SizedBox(height: 12),
          for (final risk in risks)
            Container(
              constraints: const BoxConstraints(minHeight: 55),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          risk.name,
                          style: const TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          risk.description,
                          style: const TextStyle(color: _muted, fontSize: 7),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Text(
                      risk.probability,
                      style: const TextStyle(fontSize: 8),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      risk.impact,
                      style: const TextStyle(fontSize: 8),
                    ),
                  ),
                  Expanded(
                    child: _Badge(
                      risk.severity,
                      color: risk.severity == 'Critical'
                          ? _red
                          : risk.severity == 'High'
                          ? _amber
                          : _green,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      risk.owner,
                      style: const TextStyle(color: _muted, fontSize: 8),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
