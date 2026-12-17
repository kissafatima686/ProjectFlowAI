part of '../projectflow_screens.dart';

class _TaskBoardScreen extends StatefulWidget {
  const _TaskBoardScreen({required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  State<_TaskBoardScreen> createState() => _TaskBoardScreenState();
}

class _TaskBoardScreenState extends State<_TaskBoardScreen> {
  String _view = 'Board';

  static const _tasks = <_TaskItem>[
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
    final columns = [
      ('Backlog', [_tasks[3]]),
      ('To Do', [_tasks[1], _tasks[2]]),
      ('In Progress', [_tasks[0], _tasks[1]]),
      ('In Review', [_tasks[4]]),
      ('Completed', [_tasks[0]]),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Task Management',
          subtitle: 'Organize work, remove blockers, and keep delivery moving.',
          action: 'New task',
          onAction: () => _toast(context, 'New task form opened.'),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final view in ['Board', 'List', 'Calendar'])
              _TabButton(
                label: view,
                selected: _view == view,
                onTap: () => setState(() => _view = view),
              ),
            const _SecondaryButton(label: 'Filter', icon: Icons.filter_list),
            const _Avatar(initials: 'SK', size: 25),
            const _Avatar(initials: 'DM', color: _cyan, size: 25),
            const _Avatar(initials: 'MR', color: Color(0xFFEC4899), size: 25),
          ],
        ),
        const SizedBox(height: 14),
        if (_view == 'Board')
          SizedBox(
            height: 500,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: columns.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => _KanbanColumn(
                title: columns[index].$1,
                tasks: columns[index].$2,
                onTaskTap: () => widget.onNavigate('Task Details'),
              ),
            ),
          )
        else if (_view == 'List')
          _FlowCard(
            child: Column(
              children: [
                for (final task in _tasks)
                  _TaskListRow(
                    task: task,
                    onTap: () => widget.onNavigate('Task Details'),
                  ),
              ],
            ),
          )
        else
          const _CalendarView(),
      ],
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    required this.title,
    required this.tasks,
    required this.onTaskTap,
  });

  final String title;
  final List<_TaskItem> tasks;
  final VoidCallback onTaskTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 238,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.circle, size: 8, color: _purple),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${tasks.length}',
                style: const TextStyle(color: _muted, fontSize: 8),
              ),
              const Spacer(),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 16),
                color: _muted,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (var index = 0; index < tasks.length; index++)
                  _TaskCard(task: tasks[index], onTap: onTaskTap),
                const SizedBox(height: 6),
                const _SecondaryButton(label: 'Add task', icon: Icons.add),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onTap});

  final _TaskItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: _FlowCard(
        onTap: onTap,
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Badge(
                  task.priority,
                  color: task.priority == 'Critical'
                      ? _red
                      : task.priority == 'High'
                      ? _amber
                      : _cyan,
                ),
                const Spacer(),
                const Icon(Icons.more_horiz, size: 16, color: _muted),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              task.title,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              task.project,
              style: const TextStyle(color: _muted, fontSize: 8),
            ),
            const SizedBox(height: 13),
            const Row(
              children: [
                Icon(Icons.check_box_outlined, size: 13, color: _muted),
                SizedBox(width: 4),
                Text('1/4', style: TextStyle(color: _muted, fontSize: 7)),
                SizedBox(width: 12),
                Icon(Icons.attach_file, size: 13, color: _muted),
                SizedBox(width: 4),
                Text('2', style: TextStyle(color: _muted, fontSize: 7)),
                Spacer(),
                _Avatar(initials: 'SK', size: 24),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 12,
                  color: _muted,
                ),
                const SizedBox(width: 4),
                Text(
                  task.dueDate,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
                const Spacer(),
                Text(
                  '${task.points} pts',
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskListRow extends StatelessWidget {
  const _TaskListRow({required this.task, required this.onTap});

  final _TaskItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      dense: true,
      leading: const Icon(
        Icons.check_box_outline_blank,
        color: _muted,
        size: 18,
      ),
      title: Text(task.title, style: const TextStyle(fontSize: 9)),
      subtitle: Text(
        '${task.project} · ${task.dueDate}',
        style: const TextStyle(fontSize: 8),
      ),
      trailing: _Badge(
        task.priority,
        color: task.priority == 'Critical' ? _red : _amber,
      ),
    );
  }
}

class _CalendarView extends StatelessWidget {
  const _CalendarView();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(title: 'May 2025', subtitle: 'Task due dates'),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final day in [
                'Mon',
                'Tue',
                'Wed',
                'Thu',
                'Fri',
                'Sat',
                'Sun',
              ])
                Text(day, style: TextStyle(color: _muted, fontSize: 8)),
            ],
          ),
          const SizedBox(height: 10),
          for (var week = 0; week < 5; week++)
            Row(
              children: [
                for (var day = 0; day < 7; day++)
                  Expanded(
                    child: Container(
                      height: 58,
                      margin: const EdgeInsets.all(2),
                      alignment: Alignment.topLeft,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _surface,
                        border: Border.all(color: _border),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${week * 7 + day + 1}',
                        style: const TextStyle(color: _muted, fontSize: 8),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
