part of '../projectflow_screens.dart';

class _TaskBoardScreen extends StatefulWidget {
  const _TaskBoardScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadTasks,
    required this.onCreateTask,
    required this.onUpdateTask,
    required this.onUpdateTaskStatus,
    required this.onDeleteTask,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectTask>> Function(String) onLoadTasks;
  final Future<ProjectTask> Function(String, TaskDraft) onCreateTask;
  final Future<ProjectTask> Function(String, String, TaskDraft) onUpdateTask;
  final Future<ProjectTask> Function(String, String, String) onUpdateTaskStatus;
  final Future<void> Function(String, String) onDeleteTask;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_TaskBoardScreen> createState() => _TaskBoardScreenState();
}

class _TaskBoardScreenState extends State<_TaskBoardScreen> {
  static const _statuses = [
    'Backlog',
    'To Do',
    'In Progress',
    'In Review',
    'Completed',
  ];
  static const _priorities = ['All', 'Critical', 'High', 'Medium', 'Low'];

  String _view = 'Board';
  String _priorityFilter = 'All';
  final List<ProjectPlan> _projects = [];
  List<ProjectTask> _tasks = [];
  String? _selectedProjectId;
  bool _loadingProjects = false;
  bool _loadingTasks = false;
  bool _working = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _TaskBoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  String get _selectedProjectName {
    final match = _projects
        .where((p) => p.projectId == _selectedProjectId)
        .firstOrNull;
    return match?.brief.name ?? 'Project';
  }

  List<ProjectTask> get _filteredTasks {
    if (_priorityFilter == 'All') return _tasks;
    return _tasks
        .where((task) => task.priority == _priorityFilter)
        .toList(growable: false);
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loadingProjects = true;
      _errorMessage = null;
    });
    try {
      final projects = await widget.onLoadProjects();
      final eligible = projects
          .where((project) => project.projectId != null)
          .toList(growable: false);
      final selectedId =
          eligible.any((project) => project.projectId == _selectedProjectId)
          ? _selectedProjectId
          : eligible.firstOrNull?.projectId;
      if (!mounted) return;
      setState(() {
        _projects
          ..clear()
          ..addAll(eligible);
        _selectedProjectId = selectedId;
      });
      if (selectedId != null) {
        await _loadTasks(selectedId);
      } else {
        setState(() => _tasks = []);
      }
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _loadTasks(String projectId) async {
    setState(() {
      _loadingTasks = true;
      _errorMessage = null;
    });
    try {
      final tasks = await widget.onLoadTasks(projectId);
      if (!mounted || _selectedProjectId != projectId) return;
      setState(() => _tasks = tasks);
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load tasks: $error');
    } finally {
      if (mounted) setState(() => _loadingTasks = false);
    }
  }

  Future<void> _openCreateTaskDialog({String initialStatus = 'To Do'}) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final draft = await showDialog<TaskDraft>(
      context: context,
      builder: (context) => _TaskEditorDialog(
        title: 'Create task',
        initial: TaskDraft(title: '', status: initialStatus),
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final created = await widget.onCreateTask(projectId, draft);
      if (!mounted) return;
      setState(() => _tasks = [created, ..._tasks]);
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not create task: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openEditTaskDialog(ProjectTask task) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final updatedDraft = await showDialog<TaskDraft>(
      context: context,
      builder: (context) => _TaskEditorDialog(
        title: 'Edit task',
        initial: task.toDraft(),
      ),
    );
    if (updatedDraft == null || !mounted) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.onUpdateTask(
        projectId,
        task.id,
        updatedDraft,
      );
      if (!mounted) return;
      setState(() {
        _tasks = _tasks
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not update task: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _moveTaskStatus(ProjectTask task, String newStatus) async {
    final projectId = _selectedProjectId;
    if (projectId == null || task.status == newStatus) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.onUpdateTaskStatus(
        projectId,
        task.id,
        newStatus,
      );
      if (!mounted) return;
      setState(() {
        _tasks = _tasks
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not move task: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteTask(ProjectTask task) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      await widget.onDeleteTask(projectId, task.id);
      if (!mounted) return;
      setState(() {
        _tasks = _tasks
            .where((item) => item.id != task.id)
            .toList(growable: false);
      });
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not delete task: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _handleSignInOrError(String message, bool requiresSignIn) {
    if (requiresSignIn) {
      widget.onSignInRequired();
      return;
    }
    _showError(message);
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeader(
            title: 'Task Management',
            subtitle:
                'Organize work, remove blockers, and keep delivery moving.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to manage project tasks',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your Kanban board, list, and calendar sync directly with your workspace projects.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
                const SizedBox(height: 16),
                _GradientButton(
                  label: 'Sign in',
                  icon: Icons.login,
                  onPressed: widget.onSignInRequired,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final visibleTasks = _filteredTasks;
    final columns = [
      for (final status in _statuses)
        (
          status,
          visibleTasks
              .where((task) => task.status == status)
              .toList(growable: false),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Task Management',
          subtitle: 'Organize work, remove blockers, and keep delivery moving.',
          action: _selectedProjectId != null && !_working ? 'New task' : null,
          onAction: _selectedProjectId != null && !_working
              ? () => _openCreateTaskDialog()
              : null,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _red.withValues(alpha: 0.14),
              border: Border.all(color: _red.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: _text, fontSize: 10),
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (_loadingProjects)
          const _FlowCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
          )
        else if (_projects.isEmpty)
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'No projects found yet',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Create a project plan first to start organizing tasks on your board.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
                const SizedBox(height: 16),
                _GradientButton(
                  label: 'Open AI Project Planner',
                  icon: Icons.auto_awesome,
                  onPressed: () => widget.onNavigate('AI Project Planner'),
                ),
              ],
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedProjectId,
                  isExpanded: true,
                  dropdownColor: _card,
                  style: const TextStyle(fontSize: 10, color: _text),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: _surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                  ),
                  items: [
                    for (final project in _projects)
                      DropdownMenuItem(
                        value: project.projectId,
                        child: Text(
                          project.brief.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null || value == _selectedProjectId) return;
                    setState(() => _selectedProjectId = value);
                    _loadTasks(value);
                  },
                ),
              ),
              for (final view in ['Board', 'List', 'Calendar'])
                _TabButton(
                  label: view,
                  selected: _view == view,
                  onTap: () => setState(() => _view = view),
                ),
              SizedBox(
                width: 130,
                child: DropdownButtonFormField<String>(
                  initialValue: _priorityFilter,
                  isExpanded: true,
                  dropdownColor: _card,
                  style: const TextStyle(fontSize: 10, color: _text),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: _surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                  ),
                  items: [
                    for (final priority in _priorities)
                      DropdownMenuItem(
                        value: priority,
                        child: Text(
                          priority == 'All' ? 'All priorities' : priority,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _priorityFilter = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loadingTasks)
            const _FlowCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
            )
          else if (_view == 'Board')
            SizedBox(
              height: 520,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: columns.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) => _KanbanColumn(
                  title: columns[index].$1,
                  projectName: _selectedProjectName,
                  tasks: columns[index].$2,
                  statuses: _statuses,
                  onAddTask: () =>
                      _openCreateTaskDialog(initialStatus: columns[index].$1),
                  onEditTask: _openEditTaskDialog,
                  onMoveStatus: _moveTaskStatus,
                  onDeleteTask: _deleteTask,
                ),
              ),
            )
          else if (_view == 'List')
            _FlowCard(
              child: visibleTasks.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No tasks match the current filter. Click New task to add one.',
                        style: TextStyle(color: _muted, fontSize: 10),
                      ),
                    )
                  : Column(
                      children: [
                        for (final task in visibleTasks)
                          _TaskListRow(
                            task: task,
                            projectName: _selectedProjectName,
                            onTap: () => _openEditTaskDialog(task),
                            onToggleCompleted: () => _moveTaskStatus(
                              task,
                              task.status == 'Completed'
                                  ? 'To Do'
                                  : 'Completed',
                            ),
                            onDelete: () => _deleteTask(task),
                          ),
                      ],
                    ),
            )
          else
            _CalendarView(
              tasks: visibleTasks,
              onTaskTap: _openEditTaskDialog,
            ),
        ],
      ],
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    required this.title,
    required this.projectName,
    required this.tasks,
    required this.statuses,
    required this.onAddTask,
    required this.onEditTask,
    required this.onMoveStatus,
    required this.onDeleteTask,
  });

  final String title;
  final String projectName;
  final List<ProjectTask> tasks;
  final List<String> statuses;
  final VoidCallback onAddTask;
  final ValueChanged<ProjectTask> onEditTask;
  final void Function(ProjectTask task, String newStatus) onMoveStatus;
  final ValueChanged<ProjectTask> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 248,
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
                onPressed: onAddTask,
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
                for (final task in tasks)
                  _TaskCard(
                    task: task,
                    projectName: projectName,
                    statuses: statuses,
                    onTap: () => onEditTask(task),
                    onMoveStatus: (next) => onMoveStatus(task, next),
                    onDelete: () => onDeleteTask(task),
                  ),
                const SizedBox(height: 6),
                _SecondaryButton(
                  label: 'Add task',
                  icon: Icons.add,
                  onPressed: onAddTask,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.projectName,
    required this.statuses,
    required this.onTap,
    required this.onMoveStatus,
    required this.onDelete,
  });

  final ProjectTask task;
  final String projectName;
  final List<String> statuses;
  final VoidCallback onTap;
  final ValueChanged<String> onMoveStatus;
  final VoidCallback onDelete;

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
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_horiz, size: 16, color: _muted),
                  color: _card,
                  onSelected: (action) {
                    if (action == '__delete__') {
                      onDelete();
                    } else {
                      onMoveStatus(action);
                    }
                  },
                  itemBuilder: (context) => [
                    for (final status in statuses)
                      if (status != task.status)
                        PopupMenuItem<String>(
                          value: status,
                          child: Text(
                            'Move to $status',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: '__delete__',
                      child: Text(
                        'Delete task',
                        style: TextStyle(fontSize: 11, color: _red),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.title,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              projectName,
              style: const TextStyle(color: _muted, fontSize: 8),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 12,
                  color: _muted,
                ),
                const SizedBox(width: 4),
                Text(
                  task.dueDate ?? 'No due date',
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
                const Spacer(),
                Text(
                  '${task.storyPoints} pts',
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
                const SizedBox(width: 8),
                _Avatar(initials: task.assigneeInitials, size: 22),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskListRow extends StatelessWidget {
  const _TaskListRow({
    required this.task,
    required this.projectName,
    required this.onTap,
    required this.onToggleCompleted,
    required this.onDelete,
  });

  final ProjectTask task;
  final String projectName;
  final VoidCallback onTap;
  final VoidCallback onToggleCompleted;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final completed = task.status == 'Completed';
    return ListTile(
      onTap: onTap,
      dense: true,
      leading: IconButton(
        onPressed: onToggleCompleted,
        icon: Icon(
          completed ? Icons.check_box : Icons.check_box_outline_blank,
          color: completed ? _green : _muted,
          size: 18,
        ),
      ),
      title: Text(
        task.title,
        style: TextStyle(
          fontSize: 10,
          decoration: completed ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        '$projectName · ${task.status}${task.dueDate != null ? ' · ${task.dueDate}' : ''}',
        style: const TextStyle(fontSize: 8, color: _muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Badge(
            task.priority,
            color: task.priority == 'Critical'
                ? _red
                : task.priority == 'High'
                ? _amber
                : _cyan,
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 16, color: _red),
          ),
        ],
      ),
    );
  }
}

class _CalendarView extends StatelessWidget {
  const _CalendarView({required this.tasks, required this.onTaskTap});

  final List<ProjectTask> tasks;
  final ValueChanged<ProjectTask> onTaskTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstOfMonth = DateTime(now.year, now.month, 1);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final tasksByDay = <int, List<ProjectTask>>{};
    for (final task in tasks) {
      final parsed = task.dueDate != null
          ? DateTime.tryParse(task.dueDate!)
          : null;
      if (parsed != null &&
          parsed.year == now.year &&
          parsed.month == now.month) {
        tasksByDay.putIfAbsent(parsed.day, () => []).add(task);
      }
    }

    const monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeading(
            title: '${monthNames[firstOfMonth.month - 1]} ${firstOfMonth.year}',
            subtitle: 'Task due dates (YYYY-MM-DD)',
          ),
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
                Text(day, style: const TextStyle(color: _muted, fontSize: 8)),
            ],
          ),
          const SizedBox(height: 10),
          for (var week = 0; week < 5; week++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final dayNumber = week * 7 + col + 1;
                        final inMonth = dayNumber <= daysInMonth;
                        final dayTasks = inMonth
                            ? (tasksByDay[dayNumber] ?? const <ProjectTask>[])
                            : const <ProjectTask>[];
                        return Container(
                          height: 64,
                          margin: const EdgeInsets.all(2),
                          alignment: Alignment.topLeft,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: _surface,
                            border: Border.all(color: _border),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: !inMonth
                              ? const SizedBox.shrink()
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$dayNumber',
                                      style: const TextStyle(
                                        color: _muted,
                                        fontSize: 8,
                                      ),
                                    ),
                                    if (dayTasks.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      InkWell(
                                        onTap: () => onTaskTap(dayTasks.first),
                                        child: Text(
                                          dayTasks.length == 1
                                              ? dayTasks.first.title
                                              : '${dayTasks.length} tasks',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _purple,
                                            fontSize: 7,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        );
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TaskEditorDialog extends StatefulWidget {
  const _TaskEditorDialog({required this.title, required this.initial});

  final String title;
  final TaskDraft initial;

  @override
  State<_TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<_TaskEditorDialog> {
  static const _statuses = [
    'Backlog',
    'To Do',
    'In Progress',
    'In Review',
    'Completed',
  ];
  static const _priorities = ['Critical', 'High', 'Medium', 'Low'];
  static const _storyPointChoices = [0, 1, 2, 3, 5, 8, 13, 21];

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _assigneeController;
  late final TextEditingController _dueDateController;
  late String _status;
  late String _priority;
  late int _storyPoints;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial.title);
    _descriptionController = TextEditingController(
      text: widget.initial.description,
    );
    _assigneeController = TextEditingController(
      text: widget.initial.assignee ?? '',
    );
    _dueDateController = TextEditingController(
      text: widget.initial.dueDate ?? '',
    );
    _status = _statuses.contains(widget.initial.status)
        ? widget.initial.status
        : 'To Do';
    _priority = _priorities.contains(widget.initial.priority)
        ? widget.initial.priority
        : 'Medium';
    _storyPoints = _storyPointChoices.contains(widget.initial.storyPoints)
        ? widget.initial.storyPoints
        : 3;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _assigneeController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _card,
      title: Text(widget.title, style: const TextStyle(fontSize: 14)),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _status,
                      dropdownColor: _card,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: [
                        for (final s in _statuses)
                          DropdownMenuItem(value: s, child: Text(s)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _status = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _priority,
                      dropdownColor: _card,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: [
                        for (final p in _priorities)
                          DropdownMenuItem(value: p, child: Text(p)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _priority = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _assigneeController,
                      decoration: const InputDecoration(
                        labelText: 'Assignee (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _storyPoints,
                      dropdownColor: _card,
                      decoration: const InputDecoration(
                        labelText: 'Story points',
                      ),
                      items: [
                        for (final pts in _storyPointChoices)
                          DropdownMenuItem(value: pts, child: Text('$pts')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _storyPoints = v);
                      },
                    ),
                  ),
                ],
              ),
              TextField(
                controller: _dueDateController,
                decoration: const InputDecoration(
                  labelText: 'Due date (YYYY-MM-DD, optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_titleController.text.trim().isEmpty) return;
            Navigator.of(context).pop(
              TaskDraft(
                title: _titleController.text.trim(),
                description: _descriptionController.text.trim(),
                status: _status,
                priority: _priority,
                assignee: _assigneeController.text.trim().isEmpty
                    ? null
                    : _assigneeController.text.trim(),
                dueDate: _dueDateController.text.trim().isEmpty
                    ? null
                    : _dueDateController.text.trim(),
                storyPoints: _storyPoints,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
