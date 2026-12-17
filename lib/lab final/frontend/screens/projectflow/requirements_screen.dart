part of '../projectflow_screens.dart';

class _RequirementsScreen extends StatefulWidget {
  const _RequirementsScreen();

  @override
  State<_RequirementsScreen> createState() => _RequirementsScreenState();
}

class _RequirementsScreenState extends State<_RequirementsScreen> {
  String _tab = 'All requirements';

  static const _rows = [
    _RequirementItem(
      'REQ-021',
      'Real-time task synchronization',
      'Functional',
      'Must have',
      'In progress',
      'SK',
    ),
    _RequirementItem(
      'REQ-022',
      'Biometric authentication',
      'Functional',
      'Should have',
      'Approved',
      'DM',
    ),
    _RequirementItem(
      'REQ-023',
      'Offline access to projects',
      'Non-functional',
      'Must have',
      'In review',
      'MR',
    ),
    _RequirementItem(
      'REQ-024',
      'App launch under 2 seconds',
      'Non-functional',
      'Should have',
      'Draft',
      'AT',
    ),
    _RequirementItem(
      'REQ-025',
      'Push notification preferences',
      'Functional',
      'Could have',
      'Approved',
      'SK',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _rows.where((row) {
      return _tab == 'All requirements' || row.type == _tab;
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Requirements',
          subtitle: 'Define, prioritize, and trace every product requirement.',
          action: 'Add requirement',
          onAction: () =>
              _toast(context, 'Requirement form is ready for the next step.'),
        ),
        const SizedBox(height: 20),
        const _StatsRow(
          items: [
            _MetricData(
              'Total requirements',
              '48',
              '+8 this sprint',
              Icons.description_outlined,
              _purple,
            ),
            _MetricData(
              'Approved',
              '32',
              '67% of total',
              Icons.check_circle_outline,
              _green,
            ),
            _MetricData(
              'In review',
              '09',
              '3 need attention',
              Icons.schedule,
              _amber,
            ),
            _MetricData(
              'Coverage',
              '91%',
              '+4.2%',
              Icons.shield_outlined,
              _cyan,
            ),
          ],
        ),
        const SizedBox(height: 14),
        _FlowCard(
          child: Column(
            children: [
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final tab in [
                    'All requirements',
                    'Functional',
                    'Non-functional',
                  ])
                    _TabButton(
                      label: tab,
                      selected: _tab == tab,
                      onTap: () => setState(() => _tab = tab),
                    ),
                  const SizedBox(width: 12),
                  const _SecondaryButton(
                    label: 'AI Generate',
                    icon: Icons.auto_awesome,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final row in filtered) _RequirementRow(item: row),
            ],
          ),
        ),
      ],
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({required this.item});

  final _RequirementItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              item.id,
              style: const TextStyle(color: _muted, fontSize: 8),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              item.name,
              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              item.type,
              style: const TextStyle(color: _muted, fontSize: 7),
            ),
          ),
          Expanded(
            child: _Badge(
              item.priority,
              color: item.priority == 'Must have' ? _red : _cyan,
            ),
          ),
          Expanded(
            child: _Badge(
              item.status,
              color: item.status == 'Approved' ? _green : _amber,
            ),
          ),
          const _Avatar(initials: 'SK', size: 25),
        ],
      ),
    );
  }
}
