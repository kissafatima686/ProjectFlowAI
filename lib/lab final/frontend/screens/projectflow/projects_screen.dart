part of '../projectflow_screens.dart';

class _ProjectsScreen extends StatefulWidget {
  const _ProjectsScreen({
    required this.isMobile,
    required this.signedIn,
    required this.onNavigate,
    required this.onLoadProjects,
    required this.onOpenProject,
    required this.onSetProjectArchived,
    required this.onDeleteProject,
    required this.onResumeProject,
    required this.onSignInRequired,
  });

  final bool isMobile;
  final bool signedIn;
  final ValueChanged<String> onNavigate;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final ValueChanged<ProjectPlan> onOpenProject;
  final Future<void> Function(String, bool) onSetProjectArchived;
  final Future<void> Function(String) onDeleteProject;
  final Future<ProjectPlan> Function(String) onResumeProject;
  final VoidCallback onSignInRequired;

  @override
  State<_ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<_ProjectsScreen> {
  String _query = '';
  String _filter = 'All';
  bool _listView = false;
  Future<List<ProjectPlan>>? _projectsFuture;
  String? _busyProjectId;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _projectsFuture = widget.onLoadProjects();
  }

  @override
  void didUpdateWidget(covariant _ProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) {
      _reloadProjects();
    }
  }

  void _reloadProjects() {
    if (!widget.signedIn) return;
    setState(() {
      _projectsFuture = widget.onLoadProjects();
    });
  }

  Future<void> _archiveProject(ProjectPlan project, bool archived) async {
    final projectId = project.projectId;
    if (projectId == null || _busyProjectId != null) return;
    setState(() => _busyProjectId = projectId);
    try {
      await widget.onSetProjectArchived(projectId, archived);
      if (mounted) _reloadProjects();
    } on ProjectStoreApiException catch (error) {
      _showActionError(error);
    } on FormatException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busyProjectId = null);
    }
  }

  Future<void> _deleteProject(ProjectPlan project) async {
    final projectId = project.projectId;
    if (projectId == null || _busyProjectId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete project permanently?'),
        content: Text(
          '“${project.brief.name}” and its saved plan will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyProjectId = projectId);
    try {
      await widget.onDeleteProject(projectId);
      if (mounted) _reloadProjects();
    } on ProjectStoreApiException catch (error) {
      _showActionError(error);
    } on FormatException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busyProjectId = null);
    }
  }

  Future<void> _resumeProject(ProjectPlan project) async {
    final projectId = project.projectId;
    if (projectId == null || _busyProjectId != null) return;
    setState(() => _busyProjectId = projectId);
    try {
      final completedPlan = await widget.onResumeProject(projectId);
      if (mounted) widget.onOpenProject(completedPlan);
    } on ProjectStoreApiException catch (error) {
      _showActionError(error);
    } on FormatException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busyProjectId = null);
    }
  }

  void _showActionError(ProjectStoreApiException error) {
    if (!mounted) return;
    if (error.requiresSignIn) {
      widget.onSignInRequired();
      return;
    }
    _showMessage(error.message);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'My Projects',
          subtitle: 'View your saved project plans and track their progress.',
          action: 'New project',
          onAction: () => widget.onNavigate('AI Project Planner'),
        ),
        const SizedBox(height: 22),
        if (!widget.signedIn) _signInPrompt() else _projectsContent(),
      ],
    );
  }

  Widget _signInPrompt() {
    return _FlowCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.lock_outline, color: _purple, size: 32),
          const SizedBox(height: 12),
          const Text(
            'Sign in to see your projects',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your saved plans are private to your Firebase account.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 9, height: 1.5),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: widget.onSignInRequired,
            icon: const Icon(Icons.login),
            label: const Text('Sign in'),
          ),
        ],
      ),
    );
  }

  Widget _projectsContent() {
    final future = _projectsFuture;
    if (future == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return FutureBuilder<List<ProjectPlan>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is ProjectStoreApiException && error.requiresSignIn) {
            return _signInPrompt();
          }
          return _errorPanel(error.toString());
        }

        final projects = snapshot.data ?? const <ProjectPlan>[];
        final filterOptions = const [
          'All',
          'Complete',
          'Incomplete',
          'Generating',
          'Archived',
        ];
        final filter = filterOptions.contains(_filter) ? _filter : 'All';
        final visible = projects
            .where((project) {
              final matchesQuery =
                  project.brief.name.toLowerCase().contains(_query) ||
                  project.brief.description.toLowerCase().contains(_query);
              final isArchived = project.archivedAt != null;
              final matchesFilter = filter == 'Archived'
                  ? isArchived
                  : !isArchived &&
                        (filter == 'All' ||
                            _statusLabel(project.status) == filter);
              return matchesQuery && matchesFilter;
            })
            .toList(growable: false);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: widget.isMobile ? double.infinity : 320,
                  child: _SearchBox(
                    hint: 'Search your projects...',
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                ),
                _SelectBox(
                  value: filter,
                  items: filterOptions,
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
                IconButton(
                  tooltip: 'Refresh projects',
                  onPressed: _reloadProjects,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (visible.isEmpty)
              _emptyState(filter)
            else
              _projectCards(visible),
          ],
        );
      },
    );
  }

  Widget _errorPanel(String message) {
    return _FlowCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _red, fontSize: 10),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _reloadProjects,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String filter) {
    final isEmptyProjectList = filter == 'All' && _query.isEmpty;
    return _FlowCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            isEmptyProjectList
                ? 'No saved projects yet.'
                : 'No projects match this search or filter.',
            style: const TextStyle(fontSize: 12),
          ),
          if (isEmptyProjectList) ...[
            const SizedBox(height: 8),
            const Text(
              'The Planner currently creates local drafts. Backend-saved plans appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 9),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => widget.onNavigate('AI Project Planner'),
              child: const Text('Create a project plan'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _projectCards(List<ProjectPlan> projects) {
    final cards = [
      for (final project in projects)
        _SavedProjectTile(
          project: project,
          isBusy: _busyProjectId == project.projectId,
          onOpen: () => widget.onOpenProject(project),
          onResume: project.status == ProjectPlanStatus.incomplete
              ? () => _resumeProject(project)
              : null,
          onArchive: project.projectId == null
              ? null
              : () => _archiveProject(project, project.archivedAt == null),
          onDelete: project.projectId == null
              ? null
              : () => _deleteProject(project),
        ),
    ];
    if (_listView) {
      return Column(
        children: [
          for (final card in cards) ...[card, const SizedBox(height: 12)],
        ],
      );
    }
    return LayoutBuilder(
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
            for (final card in cards) SizedBox(width: tileWidth, child: card),
          ],
        );
      },
    );
  }
}

String _statusLabel(ProjectPlanStatus status) => switch (status) {
  ProjectPlanStatus.complete => 'Complete',
  ProjectPlanStatus.incomplete => 'Incomplete',
  ProjectPlanStatus.generating => 'Generating',
};

class _SavedProjectTile extends StatelessWidget {
  const _SavedProjectTile({
    required this.project,
    required this.isBusy,
    required this.onOpen,
    required this.onResume,
    required this.onArchive,
    required this.onDelete,
  });

  final ProjectPlan project;
  final bool isBusy;
  final VoidCallback onOpen;
  final VoidCallback? onResume;
  final VoidCallback? onArchive;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isArchived = project.archivedAt != null;
    final statusColor = isArchived
        ? _muted
        : switch (project.status) {
            ProjectPlanStatus.complete => _green,
            ProjectPlanStatus.incomplete => _amber,
            ProjectPlanStatus.generating => _cyan,
          };
    final phaseProgress = (project.phases.length / 4).clamp(0.0, 1.0);

    return _FlowCard(
      onTap: isBusy ? null : onOpen,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _FolderIcon(color: isArchived ? _muted : _purple, large: true),
              const Spacer(),
              _Badge(
                isArchived ? 'Archived' : _statusLabel(project.status),
                color: statusColor,
              ),
              PopupMenuButton<String>(
                tooltip: 'Project actions',
                enabled: !isBusy,
                onSelected: (action) {
                  if (action == 'archive') onArchive?.call();
                  if (action == 'restore') onArchive?.call();
                  if (action == 'delete') onDelete?.call();
                },
                itemBuilder: (context) => [
                  if (isArchived)
                    const PopupMenuItem(
                      value: 'restore',
                      child: Text('Restore project'),
                    )
                  else
                    const PopupMenuItem(
                      value: 'archive',
                      child: Text('Archive project'),
                    ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete permanently'),
                  ),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.more_vert, color: _muted, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            project.brief.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            project.brief.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 9, height: 1.5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'GENERATED PHASES',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 7,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Text(
                '${project.phases.length}/4',
                style: const TextStyle(fontSize: 9),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _Progress(value: phaseProgress.toDouble()),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.update, color: _muted, size: 12),
              const SizedBox(width: 5),
              Text(
                _updatedLabel(project.updatedAt),
                style: const TextStyle(color: _muted, fontSize: 8),
              ),
              const Spacer(),
              if (isBusy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (onResume != null)
                TextButton(onPressed: onResume, child: const Text('Resume'))
              else
                TextButton(onPressed: onOpen, child: const Text('View plan')),
            ],
          ),
        ],
      ),
    );
  }
}

String _updatedLabel(DateTime? updatedAt) {
  if (updatedAt == null) return 'Update time unavailable';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return 'Updated ${months[updatedAt.month - 1]} ${updatedAt.day}';
}
