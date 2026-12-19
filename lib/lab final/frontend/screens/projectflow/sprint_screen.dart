part of '../projectflow_screens.dart';

class _SprintScreen extends StatefulWidget {
  const _SprintScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadSprints,
    required this.onLoadTasks,
    required this.onUpdateSprintStatus,
    required this.onDeleteSprint,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectSprint>> Function(String) onLoadSprints;
  final Future<List<ProjectTask>> Function(String) onLoadTasks;
  final Future<ProjectSprint> Function(String, String, String)
  onUpdateSprintStatus;
  final Future<void> Function(String, String) onDeleteSprint;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_SprintScreen> createState() => _SprintScreenState();
}

class _SprintScreenState extends State<_SprintScreen> {
  final List<ProjectPlan> _projects = [];
  List<ProjectSprint> _sprints = [];
  List<ProjectTask> _tasks = [];
  String? _selectedProjectId;
  String? _selectedSprintId;
  bool _loadingProjects = false;
  bool _loadingData = false;
  bool _working = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _SprintScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  ProjectSprint? get _selectedSprint => _sprints
      .where((sprint) => sprint.id == _selectedSprintId)
      .firstOrNull;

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
        await _loadSprintData(selectedId);
      } else {
        setState(() {
          _sprints = [];
          _tasks = [];
          _selectedSprintId = null;
        });
      }
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on SprintsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _loadSprintData(String projectId) async {
    setState(() {
      _loadingData = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait<Object>([
        widget.onLoadSprints(projectId),
        widget.onLoadTasks(projectId),
      ]);
      final sprints = results[0] as List<ProjectSprint>;
      final tasks = results[1] as List<ProjectTask>;
      if (!mounted || _selectedProjectId != projectId) return;
      final activeOrFirst =
          sprints.where((s) => s.status == 'Active').firstOrNull ??
          sprints.firstOrNull;
      final nextSprintId =
          sprints.any((s) => s.id == _selectedSprintId)
          ? _selectedSprintId
          : activeOrFirst?.id;
      setState(() {
        _sprints = sprints;
        _tasks = tasks;
        _selectedSprintId = nextSprintId;
      });
    } on SprintsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load sprint data: $error');
    } finally {
      if (mounted) setState(() => _loadingData = false);
    }
  }

  Future<void> _changeSprintStatus(ProjectSprint sprint, String status) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.onUpdateSprintStatus(
        projectId,
        sprint.id,
        status,
      );
      if (!mounted) return;
      setState(() {
        _sprints = _sprints
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } on SprintsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not update sprint status: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteSprint(ProjectSprint sprint) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      await widget.onDeleteSprint(projectId, sprint.id);
      if (!mounted) return;
      final remaining = _sprints
          .where((item) => item.id != sprint.id)
          .toList(growable: false);
      setState(() {
        _sprints = remaining;
        _selectedSprintId = remaining.firstOrNull?.id;
      });
    } on SprintsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not delete sprint: $error');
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
            title: 'Sprint Dashboard',
            subtitle: 'Track active sprint progress, burndown, and team load.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to manage sprints',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sprints are linked to your saved workspace projects and tasks.',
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

    final sprint = _selectedSprint;
    final sprintTaskIds = sprint?.taskIds.toSet() ?? const <String>{};
    final sprintTasks = _tasks
        .where((task) => sprintTaskIds.contains(task.id))
        .toList(growable: false);
    final totalPoints = sprintTasks.fold<int>(
      0,
      (sum, task) => sum + task.storyPoints,
    );
    final completedPoints = sprintTasks
        .where((task) => task.status == 'Completed')
        .fold<int>(0, (sum, task) => sum + task.storyPoints);
    final completedTasks = sprintTasks
        .where((task) => task.status == 'Completed')
        .length;
    final inProgressTasks = sprintTasks
        .where((task) => task.status == 'In Progress' || task.status == 'In Review')
        .length;
    final progressRatio = totalPoints > 0
        ? (completedPoints / totalPoints).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Sprint Dashboard',
          subtitle: sprint != null
              ? 'Keep the team aligned on ${sprint.name}.'
              : 'Plan and track sprint velocity across your projects.',
          action: 'Plan next sprint',
          onAction: () => widget.onNavigate('Sprint Planning'),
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
                  'Create a project plan first to plan and track sprints.',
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
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 230,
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
                    setState(() {
                      _selectedProjectId = value;
                      _selectedSprintId = null;
                    });
                    _loadSprintData(value);
                  },
                ),
              ),
              if (_sprints.isNotEmpty)
                SizedBox(
                  width: 230,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedSprintId,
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
                    ),
                    items: [
                      for (final item in _sprints)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(
                            '${item.name} (${item.status})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedSprintId = value);
                      }
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loadingData)
            const _FlowCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
            )
          else if (sprint == null)
            _FlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No sprints planned for this project yet',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Use Sprint Planning to select backlog tasks and start your first sprint.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                  const SizedBox(height: 16),
                  _GradientButton(
                    label: 'Open Sprint Planning',
                    icon: Icons.play_arrow,
                    onPressed: () => widget.onNavigate('Sprint Planning'),
                  ),
                ],
              ),
            )
          else ...[
            _FlowCard(
              padding: const EdgeInsets.all(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF282044), _surface],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 600;
                  final info = _SprintOverview(
                    sprint: sprint,
                    working: _working,
                    onSetStatus: (status) =>
                        _changeSprintStatus(sprint, status),
                    onDelete: () => _deleteSprint(sprint),
                  );
                  final progress = _SprintProgress(ratio: progressRatio);
                  return stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [info, const SizedBox(height: 18), progress],
                        )
                      : Row(
                          children: [
                            Expanded(child: info),
                            progress,
                          ],
                        );
                },
              ),
            ),
            const SizedBox(height: 14),
            _StatsRow(
              items: [
                _MetricData(
                  'Story points',
                  '$completedPoints/$totalPoints',
                  '${totalPoints - completedPoints} remaining',
                  Icons.auto_awesome,
                  _purple,
                ),
                _MetricData(
                  'Completed tasks',
                  completedTasks.toString().padLeft(2, '0'),
                  'of ${sprintTasks.length} committed',
                  Icons.check_circle_outline,
                  _green,
                ),
                _MetricData(
                  'In progress',
                  inProgressTasks.toString().padLeft(2, '0'),
                  'Active work items',
                  Icons.sync,
                  _cyan,
                ),
                _MetricData(
                  'Sprint capacity',
                  '${sprint.capacityPoints}',
                  '${sprint.capacityPoints > 0 ? ((totalPoints / sprint.capacityPoints) * 100).round() : 0}% allocated',
                  Icons.bar_chart,
                  _amber,
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 850;
                final burndown = _BurndownCard(sprintTasks: sprintTasks);
                final capacity = _TeamCapacityCard(
                  tasks: sprintTasks,
                  capacityPoints: sprint.capacityPoints,
                );
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: burndown),
                      const SizedBox(width: 14),
                      Expanded(child: capacity),
                    ],
                  );
                }
                return Column(
                  children: [
                    burndown,
                    const SizedBox(height: 14),
                    capacity,
                  ],
                );
              },
            ),
          ],
        ],
      ],
    );
  }
}

class _SprintOverview extends StatelessWidget {
  const _SprintOverview({
    required this.sprint,
    required this.working,
    required this.onSetStatus,
    required this.onDelete,
  });

  final ProjectSprint sprint;
  final bool working;
  final ValueChanged<String> onSetStatus;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final badgeColor = sprint.status == 'Active'
        ? _green
        : sprint.status == 'Completed'
        ? _cyan
        : _amber;
    final daysLeft = sprint.daysRemaining;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Badge('${sprint.status.toUpperCase()} SPRINT', color: badgeColor),
        const SizedBox(height: 10),
        Text(
          sprint.name,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        if (sprint.goal.isNotEmpty) ...[
          const SizedBox(height: 7),
          Text(
            sprint.goal,
            style: const TextStyle(color: _muted, fontSize: 10, height: 1.5),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: _muted,
                ),
                const SizedBox(width: 5),
                Text(
                  '${sprint.startDate} – ${sprint.endDate}',
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
              ],
            ),
            if (daysLeft != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule, size: 13, color: _muted),
                  const SizedBox(width: 5),
                  Text(
                    '$daysLeft days remaining',
                    style: const TextStyle(color: _muted, fontSize: 9),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (sprint.status != 'Active')
              _SecondaryButton(
                label: 'Mark active',
                icon: Icons.play_arrow,
                onPressed: working ? null : () => onSetStatus('Active'),
              ),
            if (sprint.status != 'Completed')
              _SecondaryButton(
                label: 'Complete sprint',
                icon: Icons.check,
                onPressed: working ? null : () => onSetStatus('Completed'),
              ),
            _SecondaryButton(
              label: 'Delete',
              icon: Icons.delete_outline,
              onPressed: working ? null : onDelete,
            ),
          ],
        ),
      ],
    );
  }
}

class _SprintProgress extends StatelessWidget {
  const _SprintProgress({required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) {
    final percent = (ratio * 100).round();
    return SizedBox(
      width: 116,
      height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: ratio,
              strokeWidth: 9,
              backgroundColor: const Color(0xFF252A43),
              valueColor: const AlwaysStoppedAnimation(_purple),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Text(
                'completed',
                style: TextStyle(color: _muted, fontSize: 8),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BurndownCard extends StatelessWidget {
  const _BurndownCard({required this.sprintTasks});

  final List<ProjectTask> sprintTasks;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeading(
            title: 'Sprint burndown & scope (${sprintTasks.length} tasks)',
            subtitle: 'Actual progress vs ideal trajectory',
          ),
          const SizedBox(height: 18),
          const SizedBox(height: 170, child: _SimpleLineChart(color: _cyan)),
        ],
      ),
    );
  }
}

class _TeamCapacityCard extends StatelessWidget {
  const _TeamCapacityCard({
    required this.tasks,
    required this.capacityPoints,
  });

  final List<ProjectTask> tasks;
  final int capacityPoints;

  @override
  Widget build(BuildContext context) {
    final pointsByAssignee = <String, int>{};
    for (final task in tasks) {
      final key = (task.assignee ?? '').trim().isEmpty
          ? 'Unassigned'
          : task.assignee!.trim();
      pointsByAssignee[key] = (pointsByAssignee[key] ?? 0) + task.storyPoints;
    }
    final entries = pointsByAssignee.entries.toList(growable: false);
    const palette = [_purple, _cyan, Color(0xFFEC4899), _green, _amber];

    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Team capacity',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Text(
                'No tasks committed to this sprint yet.',
                style: TextStyle(color: _muted, fontSize: 9),
              ),
            )
          else
            for (var i = 0; i < entries.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Row(
                  children: [
                    _Avatar(
                      name: entries[i].key,
                      color: palette[i % palette.length],
                      size: 25,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entries[i].key,
                            style: const TextStyle(fontSize: 9),
                          ),
                          const SizedBox(height: 5),
                          _Progress(
                            value: capacityPoints > 0
                                ? (entries[i].value / capacityPoints).clamp(
                                    0.0,
                                    1.0,
                                  )
                                : 0.0,
                            color: palette[i % palette.length],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${entries[i].value} pts',
                      style: const TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
