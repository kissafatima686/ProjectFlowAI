part of '../projectflow_screens.dart';

class _TeamScreen extends StatefulWidget {
  const _TeamScreen({required this.isMobile});

  final bool isMobile;

  @override
  State<_TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<_TeamScreen> {
  String _query = '';

  static const people = [
    _PersonItem('Sarah Kim', 'Lead Product Designer', 'Design', '84%', _purple),
    _PersonItem('David Morgan', 'Senior Engineer', 'Engineering', '72%', _cyan),
    _PersonItem(
      'Maya Rao',
      'Product Manager',
      'Product',
      '91%',
      Color(0xFFEC4899),
    ),
    _PersonItem(
      'Alex Turner',
      'Frontend Engineer',
      'Engineering',
      '66%',
      _green,
    ),
    _PersonItem('Noah Wilson', 'QA Engineer', 'Quality', '58%', _amber),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = people
        .where((person) => person.name.toLowerCase().contains(_query))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Team Management',
          subtitle: 'Manage access, roles, and capacity across your workspace.',
          action: 'Invite member',
          onAction: () => _toast(context, 'Invite form opened.'),
        ),
        const SizedBox(height: 18),
        _FlowCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SearchBox(
                      hint: 'Search team...',
                      onChanged: (value) =>
                          setState(() => _query = value.toLowerCase()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _SecondaryButton(
                    label: 'All roles',
                    icon: Icons.filter_list,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < filtered.length; i++)
                _TeamMemberRow(
                  person: filtered[i],
                  compact: widget.isMobile,
                  isAway: filtered[i].name == 'Noah Wilson',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TeamMemberRow extends StatelessWidget {
  const _TeamMemberRow({
    required this.person,
    required this.compact,
    required this.isAway,
  });

  final _PersonItem person;
  final bool compact;
  final bool isAway;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          _Avatar(name: person.name, color: person.color, size: 36),
          const SizedBox(width: 9),
          Expanded(
            flex: 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  person.role,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ),
          if (!compact) ...[
            Expanded(child: _Badge(person.department, color: _cyan)),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      const Expanded(child: _Eyebrow('WORKLOAD')),
                      Text(
                        person.workload,
                        style: const TextStyle(fontSize: 7),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _Progress(
                    value: int.parse(person.workload.replaceAll('%', '')) / 100,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Row(
              children: [
                Icon(Icons.circle, size: 6, color: isAway ? _amber : _green),
                const SizedBox(width: 4),
                Text(
                  isAway ? 'Away' : 'Online',
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ],
          const SizedBox(width: 6),
          const Icon(Icons.more_horiz, color: _muted, size: 17),
        ],
      ),
    );
  }
}
