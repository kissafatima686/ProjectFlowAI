part of '../projectflow_screens.dart';

class _ProjectsScreen extends StatefulWidget {
  const _ProjectsScreen({required this.isMobile, required this.onNavigate});

  final bool isMobile;
  final ValueChanged<String> onNavigate;

  @override
  State<_ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<_ProjectsScreen> {
  String _query = '';
  String _filter = 'All';
  bool _listView = false;

  static const _projects = <_ProjectItem>[
    _ProjectItem(
      'ProjectFlow Mobile App',
      'Native mobile experience for teams on the move.',
      78,
      'On track',
      'Jun 24',
      _purple,
    ),
    _ProjectItem(
      'Customer Portal 2.0',
      'Redesigned self-service customer experience.',
      62,
      'At risk',
      'Jul 08',
      _cyan,
    ),
    _ProjectItem(
      'AI Analytics Engine',
      'Predictive insights and reporting infrastructure.',
      46,
      'On track',
      'Aug 18',
      Color(0xFFEC4899),
    ),
    _ProjectItem(
      'Website Redesign',
      'New marketing site and content platform.',
      92,
      'On track',
      'May 30',
      _cyan,
    ),
    _ProjectItem(
      'API Platform',
      'Public developer API and documentation.',
      34,
      'Delayed',
      'Sep 12',
      _amber,
    ),
    _ProjectItem(
      'Design System',
      'Unified components across every product.',
      84,
      'On track',
      'Jun 02',
      _green,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final visible = _projects.where((project) {
      final matchesQuery = project.name.toLowerCase().contains(_query);
      final matchesFilter = _filter == 'All' || project.status == _filter;
      return matchesQuery && matchesFilter;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'My Projects',
          subtitle: 'Plan, track, and deliver your team’s most important work.',
          action: 'New project',
          onAction: () => widget.onNavigate('AI Project Planner'),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: widget.isMobile ? double.infinity : 320,
              child: _SearchBox(
                hint: 'Search projects...',
                onChanged: (value) =>
                    setState(() => _query = value.toLowerCase()),
              ),
            ),
            _SelectBox(
              value: _filter,
              items: const ['All', 'On track', 'At risk', 'Delayed'],
              onChanged: (value) => setState(() => _filter = value),
            ),
            _IconToggle(
              selected: !_listView,
              icon: Icons.grid_view_rounded,
              onPressed: () => setState(() => _listView = false),
            ),
            _IconToggle(
              selected: _listView,
              icon: Icons.view_list_rounded,
              onPressed: () => setState(() => _listView = true),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_listView)
          _ProjectList(projects: visible, onOpen: widget.onNavigate)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 600
                  ? 1
                  : constraints.maxWidth < 1050
                  ? 2
                  : 3;
              const gap = 14.0;
              final tileWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final project in visible)
                    SizedBox(
                      width: tileWidth,
                      child: _ProjectTile(
                        project: project,
                        onTap: () =>
                            widget.onNavigate('Task Management Dashboard'),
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

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({required this.project, required this.onTap});

  final _ProjectItem project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _FolderIcon(color: project.color, large: true),
              const Spacer(),
              _Badge(
                project.status,
                color: project.status == 'At risk'
                    ? _amber
                    : project.status == 'Delayed'
                    ? _red
                    : _green,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            project.name,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            project.description,
            style: const TextStyle(color: _muted, fontSize: 9, height: 1.5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'PROGRESS',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 7,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Text('${project.progress}%', style: const TextStyle(fontSize: 9)),
            ],
          ),
          const SizedBox(height: 6),
          _Progress(value: project.progress / 100),
          const SizedBox(height: 16),
          Row(
            children: [
              const _Avatar(initials: 'AM'),
              const _Avatar(initials: 'SK', color: _cyan),
              const _Avatar(initials: 'DM', color: Color(0xFFEC4899)),
              const Spacer(),
              const Icon(
                Icons.calendar_today_outlined,
                color: _muted,
                size: 12,
              ),
              const SizedBox(width: 5),
              Text(
                project.dueDate,
                style: const TextStyle(color: _muted, fontSize: 8),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProjectList extends StatelessWidget {
  const _ProjectList({required this.projects, required this.onOpen});

  final List<_ProjectItem> projects;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (final project in projects)
            _ProjectRow(
              project: project,
              onTap: () => onOpen('Task Management Dashboard'),
            ),
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project, required this.onTap});

  final _ProjectItem project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _border)),
        ),
        child: Row(
          children: [
            _FolderIcon(color: project.color),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(
                project.name,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: _Badge(project.status, color: _green)),
            Expanded(
              child: Text(
                '${project.progress}%',
                style: const TextStyle(fontSize: 9),
              ),
            ),
            Text(
              project.dueDate,
              style: const TextStyle(color: _muted, fontSize: 8),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.chevron_right, color: _muted, size: 16),
          ],
        ),
      ),
    );
  }
}
