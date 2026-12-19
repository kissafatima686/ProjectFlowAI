part of '../projectflow_screens.dart';

class _RequirementsScreen extends StatefulWidget {
  const _RequirementsScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadRequirements,
    required this.onGenerateRequirementDrafts,
    required this.onSaveRequirementDrafts,
    required this.onCreateRequirement,
    required this.onUpdateRequirement,
    required this.onDeleteRequirement,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectRequirement>> Function(String) onLoadRequirements;
  final Future<List<RequirementDraft>> Function(String)
  onGenerateRequirementDrafts;
  final Future<List<ProjectRequirement>> Function(
    String,
    List<RequirementDraft>,
  )
  onSaveRequirementDrafts;
  final Future<ProjectRequirement> Function(String, RequirementDraft)
  onCreateRequirement;
  final Future<ProjectRequirement> Function(
    String,
    ProjectRequirement,
    RequirementDraft,
  )
  onUpdateRequirement;
  final Future<void> Function(String, String) onDeleteRequirement;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_RequirementsScreen> createState() => _RequirementsScreenState();
}

class _RequirementsScreenState extends State<_RequirementsScreen> {
  final List<ProjectPlan> _projects = [];
  List<ProjectRequirement> _requirements = [];
  String? _selectedProjectId;
  String _filter = 'All requirements';
  String? _errorMessage;
  bool _loadingProjects = false;
  bool _loadingRequirements = false;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _RequirementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loadingProjects = true;
      _errorMessage = null;
    });
    try {
      final projects = await widget.onLoadProjects();
      final eligibleProjects = projects
          .where((project) => project.projectId != null)
          .toList(growable: false);
      final selectedId =
          eligibleProjects.any(
            (project) => project.projectId == _selectedProjectId,
          )
          ? _selectedProjectId
          : eligibleProjects.firstOrNull?.projectId;
      if (!mounted) return;
      setState(() {
        _projects
          ..clear()
          ..addAll(eligibleProjects);
        _selectedProjectId = selectedId;
      });
      if (selectedId != null) {
        await _loadRequirements(selectedId);
      } else {
        setState(() => _requirements = []);
      }
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _selectProject(String? projectId) async {
    if (projectId == null || projectId == _selectedProjectId) return;
    setState(() {
      _selectedProjectId = projectId;
      _requirements = [];
    });
    await _loadRequirements(projectId);
  }

  Future<void> _loadRequirements(String projectId) async {
    setState(() {
      _loadingRequirements = true;
      _errorMessage = null;
    });
    try {
      final requirements = await widget.onLoadRequirements(projectId);
      if (mounted) setState(() => _requirements = requirements);
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not load requirements: $error');
    } finally {
      if (mounted) setState(() => _loadingRequirements = false);
    }
  }

  Future<void> _addRequirement() async {
    final projectId = _selectedProjectId;
    if (projectId == null || _working) return;
    final draft = await _editRequirement();
    if (draft == null || !mounted) return;
    setState(() => _working = true);
    try {
      await widget.onCreateRequirement(projectId, draft);
      await _loadRequirements(projectId);
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not save requirement: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _editExisting(ProjectRequirement requirement) async {
    final projectId = _selectedProjectId;
    if (projectId == null || _working) return;
    final changes = await _editRequirement(requirement);
    if (changes == null || !mounted) return;
    setState(() => _working = true);
    try {
      await widget.onUpdateRequirement(projectId, requirement, changes);
      await _loadRequirements(projectId);
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not update requirement: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<RequirementDraft?> _editRequirement([ProjectRequirement? existing]) =>
      showDialog<RequirementDraft>(
        context: context,
        builder: (context) => _RequirementEditorDialog(existing: existing),
      );

  Future<void> _deleteRequirement(ProjectRequirement requirement) async {
    final projectId = _selectedProjectId;
    if (projectId == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete requirement?'),
        content: Text('“${requirement.title}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _working = true);
    try {
      await widget.onDeleteRequirement(projectId, requirement.id);
      await _loadRequirements(projectId);
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not delete requirement: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _generateWithAi() async {
    final projectId = _selectedProjectId;
    if (projectId == null || _working) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final drafts = await widget.onGenerateRequirementDrafts(projectId);
      if (!mounted) return;
      final saveDrafts = await _reviewGeneratedRequirements(drafts);
      if (saveDrafts != true || !mounted) return;
      await widget.onSaveRequirementDrafts(projectId, drafts);
      await _loadRequirements(projectId);
      _showMessage('${drafts.length} requirements saved as drafts.');
    } on ProjectStoreApiException catch (error) {
      _handleApiError(error);
    } on Exception catch (error) {
      _showError('Could not generate requirements: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<bool?> _reviewGeneratedRequirements(List<RequirementDraft> drafts) =>
      showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Review ${drafts.length} AI suggestions'),
          content: SizedBox(
            width: 520,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: drafts.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final draft = drafts[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(draft.title),
                  subtitle: Text(
                    '${draft.type} · ${draft.priority}\n${draft.description}',
                  ),
                  isThreeLine: true,
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save all as drafts'),
            ),
          ],
        ),
      );

  void _handleApiError(ProjectStoreApiException error) {
    if (!mounted) return;
    if (error.requiresSignIn) {
      widget.onSignInRequired();
    } else {
      _showError(error.message);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.signedIn) return _signInPrompt();
    final selectedProject = _projects
        .where((project) => project.projectId == _selectedProjectId)
        .firstOrNull;
    final filtered = _requirements.where(
      (item) => _filter == 'All requirements' || item.type == _filter,
    );
    final total = _requirements.length;
    final approved = _requirements
        .where((item) => item.status == 'Approved')
        .length;
    final inReview = _requirements
        .where((item) => item.status == 'In review')
        .length;
    final drafts = _requirements.where((item) => item.status == 'Draft').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Requirements',
          subtitle: 'Define, prioritize, and trace every product requirement for a project.',
          action: selectedProject == null ? null : 'Add requirement',
          onAction: selectedProject == null ? null : _addRequirement,
        ),
        const SizedBox(height: 18),
        if (_loadingProjects)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_projects.isEmpty)
          _emptyProjects()
        else ...[
          _projectPicker(),
          const SizedBox(height: 14),
          _StatsRow(
            items: [
              _MetricData(
                'Total requirements',
                total.toString(),
                selectedProject?.brief.name ?? 'Selected project',
                Icons.description_outlined,
                _purple,
              ),
              _MetricData(
                'Approved',
                approved.toString(),
                'Ready for delivery',
                Icons.check_circle_outline,
                _green,
              ),
              _MetricData(
                'In review',
                inReview.toString(),
                'Awaiting approval',
                Icons.schedule,
                _amber,
              ),
              _MetricData(
                'Draft',
                drafts.toString(),
                'Not yet approved',
                Icons.edit_note,
                _cyan,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _requirementsPanel(filtered.toList(growable: false)),
        ],
      ],
    );
  }

  Widget _signInPrompt() => _FlowCard(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Icon(Icons.lock_outline, color: _purple, size: 32),
        const SizedBox(height: 12),
        const Text(
          'Sign in to manage requirements',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Requirements are saved privately with your Firebase projects.',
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

  Widget _emptyProjects() => _FlowCard(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text(
          'Create a saved project before managing requirements.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => widget.onNavigate('AI Project Planner'),
          child: const Text('Open AI Project Planner'),
        ),
      ],
    ),
  );

  Widget _projectPicker() => _FlowCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(
      children: [
        const Icon(Icons.folder_open_outlined, color: _purple, size: 18),
        const SizedBox(width: 10),
        const Text(
          'PROJECT',
          style: TextStyle(color: _muted, fontSize: 8, letterSpacing: 0.6),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButton<String>(
            isExpanded: true,
            value: _selectedProjectId,
            underline: const SizedBox.shrink(),
            dropdownColor: _card,
            items: [
              for (final project in _projects)
                if (project.projectId != null)
                  DropdownMenuItem(
                    value: project.projectId,
                    child: Text(
                      project.brief.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
            ],
            onChanged: _working ? null : _selectProject,
          ),
        ),
        IconButton(
          tooltip: 'Refresh requirements',
          onPressed: _working || _selectedProjectId == null
              ? null
              : () => _loadRequirements(_selectedProjectId!),
          icon: const Icon(Icons.refresh, size: 17),
        ),
      ],
    ),
  );

  Widget _requirementsPanel(List<ProjectRequirement> requirements) {
    if (_loadingRequirements) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_errorMessage != null) {
      return _FlowCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _red, fontSize: 10),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _selectedProjectId == null
                  ? _loadProjects
                  : () => _loadRequirements(_selectedProjectId!),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final filter in [
                'All requirements',
                'Functional',
                'Non-functional',
              ])
                _TabButton(
                  label: filter,
                  selected: _filter == filter,
                  onTap: () => setState(() => _filter = filter),
                ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _working || _selectedProjectId == null
                    ? null
                    : _generateWithAi,
                icon: const Icon(Icons.auto_awesome, size: 14),
                label: Text(_working ? 'Generating...' : 'AI Generate'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _text,
                  backgroundColor: Colors.white.withValues(alpha: 0.025),
                  side: const BorderSide(color: _border),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (_working) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (requirements.isEmpty && !_working) ...[
            const SizedBox(height: 18),
            Center(
              child: Text(
                _requirements.isEmpty
                    ? 'No requirements for this project yet.'
                    : 'No requirements match this filter.',
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (final requirement in requirements)
              _RequirementRow(
                item: requirement,
                isMobile: MediaQuery.sizeOf(context).width < 700,
                isBusy: _working,
                onEdit: () => _editExisting(requirement),
                onDelete: () => _deleteRequirement(requirement),
              ),
          ],
        ],
      ),
    );
  }
}

class _RequirementEditorDialog extends StatefulWidget {
  const _RequirementEditorDialog({required this.existing});

  final ProjectRequirement? existing;

  @override
  State<_RequirementEditorDialog> createState() =>
      _RequirementEditorDialogState();
}

class _RequirementEditorDialogState extends State<_RequirementEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late String _type;
  late String _priority;
  late String _status;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _type = existing?.type ?? 'Functional';
    _priority = existing?.priority ?? 'Should have';
    _status = existing?.status ?? 'Draft';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.existing == null ? 'Add requirement' : 'Edit requirement',
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: _requiredValidator,
              ),
              TextFormField(
                controller: _descriptionController,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: _requiredValidator,
              ),
              _dropdown(
                label: 'Type',
                value: _type,
                options: const ['Functional', 'Non-functional'],
                onChanged: (value) => setState(() => _type = value),
              ),
              _dropdown(
                label: 'Priority',
                value: _priority,
                options: const ['Must have', 'Should have', 'Could have'],
                onChanged: (value) => setState(() => _priority = value),
              ),
              _dropdown(
                label: 'Status',
                value: _status,
                options: const ['Draft', 'In review', 'Approved'],
                onChanged: (value) => setState(() => _status = value),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );

  DropdownButtonFormField<String> _dropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final option in options)
        DropdownMenuItem(value: option, child: Text(option)),
    ],
    onChanged: (value) {
      if (value != null) onChanged(value);
    },
  );

  String? _requiredValidator(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(
      context,
      RequirementDraft(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        type: _type,
        priority: _priority,
        status: _status,
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({
    required this.item,
    required this.isMobile,
    required this.isBusy,
    required this.onEdit,
    required this.onDelete,
  });

  final ProjectRequirement item;
  final bool isMobile;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final priorityColor = switch (item.priority) {
      'Must have' => _red,
      'Should have' => _amber,
      _ => _cyan,
    };
    final statusColor = item.status == 'Approved'
        ? _green
        : item.status == 'In review'
        ? _amber
        : _muted;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _requirementLabel(item.id),
                      style: const TextStyle(color: _muted, fontSize: 8),
                    ),
                    const Spacer(),
                    _Badge(item.priority, color: priorityColor),
                    const SizedBox(width: 6),
                    _Badge(item.status, color: statusColor),
                    _requirementActions(),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.description,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 8,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  item.type,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            )
          : Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(
                    _requirementLabel(item.id),
                    style: const TextStyle(color: _muted, fontSize: 8),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        item.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 7),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    item.type,
                    style: const TextStyle(color: _muted, fontSize: 7),
                  ),
                ),
                Expanded(child: _Badge(item.priority, color: priorityColor)),
                Expanded(child: _Badge(item.status, color: statusColor)),
                _requirementActions(),
              ],
            ),
    );
  }

  Widget _requirementActions() => PopupMenuButton<String>(
    tooltip: 'Requirement actions',
    enabled: !isBusy,
    onSelected: (action) {
      if (action == 'edit') onEdit();
      if (action == 'delete') onDelete();
    },
    itemBuilder: (context) => const [
      PopupMenuItem(value: 'edit', child: Text('Edit')),
      PopupMenuItem(value: 'delete', child: Text('Delete')),
    ],
    child: const Padding(
      padding: EdgeInsets.all(6),
      child: Icon(Icons.more_vert, color: _muted, size: 17),
    ),
  );
}

String _requirementLabel(String id) =>
    'REQ-${id.length > 6 ? id.substring(id.length - 6).toUpperCase() : id.toUpperCase()}';
