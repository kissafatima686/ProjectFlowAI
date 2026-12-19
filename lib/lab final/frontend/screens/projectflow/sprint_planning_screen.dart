part of '../projectflow_screens.dart';

class _SprintPlanningScreen extends StatefulWidget {
  const _SprintPlanningScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadTasks,
    required this.onCreateSprint,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectTask>> Function(String) onLoadTasks;
  final Future<ProjectSprint> Function(String, SprintDraft) onCreateSprint;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_SprintPlanningScreen> createState() => _SprintPlanningScreenState();
}

class _SprintPlanningScreenState extends State<_SprintPlanningScreen> {
  final TextEditingController _nameController = TextEditingController(
    text: 'Sprint 1 — Core Delivery',
  );
  final TextEditingController _goalController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _capacityController = TextEditingController(
    text: '60',
  );

  final List<ProjectPlan> _projects = [];
  List<ProjectTask> _tasks = [];
  final Set<String> _selectedTaskIds = {};
  String? _selectedProjectId;
  bool _loadingProjects = false;
  bool _loadingTasks = false;
  bool _creating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final end = now.add(const Duration(days: 14));
    _startDateController.text = _formatDate(now);
    _endDateController.text = _formatDate(end);
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _SprintPlanningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _goalController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  int get _capacityPoints => int.tryParse(_capacityController.text.trim()) ?? 60;

  int get _committedPoints => _tasks
      .where((task) => _selectedTaskIds.contains(task.id))
      .fold<int>(0, (sum, task) => sum + task.storyPoints);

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
        setState(() {
          _tasks = [];
          _selectedTaskIds.clear();
        });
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
      setState(() {
        _tasks = tasks;
        _selectedTaskIds
          ..clear()
          ..addAll(
            tasks
                .where((task) => task.status != 'Completed')
                .take(4)
                .map((task) => task.id),
          );
      });
    } on TasksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load backlog tasks: $error');
    } finally {
      if (mounted) setState(() => _loadingTasks = false);
    }
  }

  Future<void> _startSprint() async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final name = _nameController.text.trim();
    final startDate = _startDateController.text.trim();
    final endDate = _endDateController.text.trim();
    final capacity = _capacityPoints;
    if (name.isEmpty || startDate.isEmpty || endDate.isEmpty || capacity <= 0) {
      _showError('Enter sprint name, start date, end date, and valid capacity.');
      return;
    }
    setState(() {
      _creating = true;
      _errorMessage = null;
    });
    try {
      await widget.onCreateSprint(
        projectId,
        SprintDraft(
          name: name,
          goal: _goalController.text.trim(),
          startDate: startDate,
          endDate: endDate,
          capacityPoints: capacity,
          status: 'Active',
          taskIds: _selectedTaskIds.toList(growable: false),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name started.')),
      );
      widget.onNavigate('Sprint Dashboard');
    } on SprintsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not start sprint: $error');
    } finally {
      if (mounted) setState(() => _creating = false);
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
            title: 'Sprint Planning',
            subtitle: 'Balance team capacity and commit to the right work.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to plan sprints',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Commit real project tasks to sprints and track capacity.',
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

    final totalBacklogPoints = _tasks.fold<int>(
      0,
      (sum, task) => sum + task.storyPoints,
    );
    final capacity = _capacityPoints > 0 ? _capacityPoints : 1;
    final capacityRatio = (_committedPoints / capacity).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Sprint Planning',
          subtitle: 'Balance team capacity and commit to the right work.',
          action: _selectedProjectId != null && !_creating
              ? 'Start sprint'
              : null,
          onAction: _selectedProjectId != null && !_creating
              ? _startSprint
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
                  'Create a project plan first to plan a sprint.',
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
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 240,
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
                  setState(() => _selectedProjectId = value);
                  _loadTasks(value);
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 950;
              final backlogCard = _FlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CardHeading(
                      title: 'Product backlog',
                      subtitle:
                          '${_tasks.length} tasks · $totalBacklogPoints story points',
                    ),
                    const SizedBox(height: 8),
                    if (_loadingTasks)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_tasks.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'No tasks in this project yet. Add tasks on the Task Management board to include them in a sprint.',
                              style: TextStyle(color: _muted, fontSize: 10),
                            ),
                            const SizedBox(height: 12),
                            _SecondaryButton(
                              label: 'Go to Task Management',
                              onPressed: () =>
                                  widget.onNavigate('Task Management Dashboard'),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final task in _tasks)
                        _BacklogRow(
                          task: task,
                          selected: _selectedTaskIds.contains(task.id),
                          onChanged: (checked) {
                            setState(() {
                              if (checked) {
                                _selectedTaskIds.add(task.id);
                              } else {
                                _selectedTaskIds.remove(task.id);
                              }
                            });
                          },
                        ),
                  ],
                ),
              );

              final capacityPanel = _FlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Eyebrow('NEW SPRINT'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(
                        labelText: 'Sprint name',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _startDateController,
                            style: const TextStyle(fontSize: 10, color: _text),
                            decoration: const InputDecoration(
                              labelText: 'Start date',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _endDateController,
                            style: const TextStyle(fontSize: 10, color: _text),
                            decoration: const InputDecoration(
                              labelText: 'End date',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _capacityController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 10, color: _text),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Capacity (story points)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _goalController,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 10, color: _text),
                      decoration: const InputDecoration(
                        labelText: 'Sprint goal',
                        hintText: 'What should the team achieve this sprint?',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Column(
                        children: [
                          Text(
                            '$_committedPoints',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'of $_capacityPoints points',
                            style: const TextStyle(color: _muted, fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Progress(value: capacityRatio),
                    const SizedBox(height: 7),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Team capacity',
                          style: TextStyle(color: _muted, fontSize: 8),
                        ),
                        Text(
                          '${(capacityRatio * 100).round()}%',
                          style: const TextStyle(fontSize: 8),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _GradientButton(
                      label: _creating ? 'Starting...' : 'Start sprint',
                      icon: Icons.play_arrow,
                      onPressed: _creating ? null : _startSprint,
                    ),
                  ],
                ),
              );

              return Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Expanded(flex: 7, child: backlogCard)
                  else
                    backlogCard,
                  SizedBox(width: wide ? 14 : 0, height: wide ? 0 : 14),
                  if (wide)
                    Expanded(flex: 3, child: capacityPanel)
                  else
                    capacityPanel,
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _BacklogRow extends StatelessWidget {
  const _BacklogRow({
    required this.task,
    required this.selected,
    required this.onChanged,
  });

  final ProjectTask task;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: (value) => onChanged(value ?? false),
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
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  task.status,
                  style: const TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          ),
          _Badge(
            task.priority,
            color: task.priority == 'Critical'
                ? _red
                : task.priority == 'High'
                ? _amber
                : _cyan,
          ),
          const SizedBox(width: 8),
          _Avatar(initials: task.assigneeInitials, size: 23),
          const SizedBox(width: 8),
          Text('${task.storyPoints} pts', style: const TextStyle(fontSize: 8)),
        ],
      ),
    );
  }
}
