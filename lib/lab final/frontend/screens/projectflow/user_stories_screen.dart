part of '../projectflow_screens.dart';

class _UserStoriesScreen extends StatefulWidget {
  const _UserStoriesScreen({
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadRequirements,
    required this.onLoadUserStories,
    required this.onGenerateUserStory,
    required this.onCreateUserStory,
    required this.onUpdateUserStory,
    required this.onDeleteUserStory,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectRequirement>> Function(String) onLoadRequirements;
  final Future<List<UserStory>> Function(String) onLoadUserStories;
  final Future<UserStoryDraft> Function(String, UserStoryGenerateRequest)
  onGenerateUserStory;
  final Future<UserStory> Function(String, UserStoryDraft) onCreateUserStory;
  final Future<UserStory> Function(String, String, UserStoryDraft)
  onUpdateUserStory;
  final Future<void> Function(String, String) onDeleteUserStory;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_UserStoriesScreen> createState() => _UserStoriesScreenState();
}

class _UserStoriesScreenState extends State<_UserStoriesScreen> {
  static const _roles = [
    'Project team member',
    'Project manager',
    'Product owner',
    'QA engineer',
    'Workspace admin',
  ];

  final TextEditingController _functionalityController =
      TextEditingController();
  final List<ProjectPlan> _projects = [];
  List<ProjectRequirement> _requirements = [];
  List<UserStory> _stories = [];
  String? _selectedProjectId;
  String? _selectedRequirementId;
  String _selectedRole = _roles.first;

  UserStoryDraft? _activeDraft;
  String? _editingStoryId;
  final Set<int> _checkedCriteria = {};

  bool _loadingProjects = false;
  bool _loadingProjectData = false;
  bool _generating = false;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _UserStoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  @override
  void dispose() {
    _functionalityController.dispose();
    super.dispose();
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
        await _loadProjectData(selectedId);
      } else {
        setState(() {
          _requirements = [];
          _stories = [];
          _selectedRequirementId = null;
        });
      }
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on UserStoriesApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _loadProjectData(String projectId) async {
    setState(() {
      _loadingProjectData = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait<Object>([
        widget.onLoadRequirements(projectId),
        widget.onLoadUserStories(projectId),
      ]);
      final requirements = results[0] as List<ProjectRequirement>;
      final stories = results[1] as List<UserStory>;
      if (!mounted || _selectedProjectId != projectId) return;
      final selectedReq =
          requirements.any((req) => req.id == _selectedRequirementId)
          ? _selectedRequirementId
          : null;
      setState(() {
        _requirements = requirements;
        _stories = stories;
        _selectedRequirementId = selectedReq;
      });
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on UserStoriesApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load project stories: $error');
    } finally {
      if (mounted) setState(() => _loadingProjectData = false);
    }
  }

  Future<void> _generateStory() async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final functionality = _functionalityController.text.trim();
    if (functionality.isEmpty) {
      _showError('Enter the functionality you want the user story to cover.');
      return;
    }
    setState(() {
      _generating = true;
      _errorMessage = null;
    });
    try {
      final draft = await widget.onGenerateUserStory(
        projectId,
        UserStoryGenerateRequest(
          requirementId: _selectedRequirementId,
          userRole: _selectedRole,
          functionality: functionality,
        ),
      );
      if (!mounted) return;
      setState(() {
        _activeDraft = draft;
        _editingStoryId = null;
        _checkedCriteria
          ..clear()
          ..addAll(List.generate(draft.acceptanceCriteria.length, (i) => i));
      });
    } on UserStoriesApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not generate user story: $error');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _saveActiveStory() async {
    final projectId = _selectedProjectId;
    final draft = _activeDraft;
    if (projectId == null || draft == null) return;
    final approvedDraft = draft.copyWith(status: 'Approved');
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      final UserStory saved;
      if (_editingStoryId != null) {
        saved = await widget.onUpdateUserStory(
          projectId,
          _editingStoryId!,
          approvedDraft,
        );
      } else {
        saved = await widget.onCreateUserStory(projectId, approvedDraft);
      }
      if (!mounted) return;
      setState(() {
        _stories = [
          saved,
          ..._stories.where((story) => story.id != saved.id),
        ];
        _activeDraft = saved.toDraft();
        _editingStoryId = saved.id;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User story approved and saved.')),
      );
    } on UserStoriesApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not save user story: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteStory(UserStory story) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await widget.onDeleteUserStory(projectId, story.id);
      if (!mounted) return;
      setState(() {
        _stories = _stories.where((item) => item.id != story.id).toList();
        if (_editingStoryId == story.id) {
          _editingStoryId = null;
          _activeDraft = null;
          _checkedCriteria.clear();
        }
      });
    } on UserStoriesApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not delete user story: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editActiveDraft() async {
    final draft = _activeDraft;
    if (draft == null) return;
    final edited = await showDialog<UserStoryDraft>(
      context: context,
      builder: (context) => _EditUserStoryDialog(initial: draft),
    );
    if (edited == null || !mounted) return;
    setState(() {
      _activeDraft = edited;
      _checkedCriteria
        ..clear()
        ..addAll(List.generate(edited.acceptanceCriteria.length, (i) => i));
    });
  }

  void _selectSavedStory(UserStory story) {
    setState(() {
      _activeDraft = story.toDraft();
      _editingStoryId = story.id;
      _checkedCriteria
        ..clear()
        ..addAll(List.generate(story.acceptanceCriteria.length, (i) => i));
    });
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
            title: 'User Story Generator',
            subtitle:
                'Transform requirements into clear, testable stories with AI.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to generate and save user stories',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'User stories are linked to your saved projects and requirements.',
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'User Story Generator',
          subtitle:
              'Transform requirements into clear, testable stories with AI.',
          action: _loadingProjects ? null : 'Refresh',
          onAction: _loadingProjects ? null : _loadProjects,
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
        const SizedBox(height: 20),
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
                  'Create a project plan first so AI can tailor user stories to your project.',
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
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 850;
              final formCard = _FlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _AiHeading(
                      title: 'Generate a user story',
                      subtitle:
                          'Provide context and let AI shape the narrative.',
                    ),
                    _ProjectDropdownField(
                      label: 'PROJECT',
                      value: _selectedProjectId,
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
                        if (value == null || value == _selectedProjectId) {
                          return;
                        }
                        setState(() {
                          _selectedProjectId = value;
                          _selectedRequirementId = null;
                          _activeDraft = null;
                          _editingStoryId = null;
                        });
                        _loadProjectData(value);
                      },
                    ),
                    _ProjectDropdownField<String?>(
                      label: 'LINKED REQUIREMENT',
                      value: _selectedRequirementId,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None (general project story)'),
                        ),
                        for (final req in _requirements)
                          DropdownMenuItem<String?>(
                            value: req.id,
                            child: Text(
                              req.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedRequirementId = value);
                        if (value != null &&
                            _functionalityController.text.trim().isEmpty) {
                          final match = _requirements
                              .where((r) => r.id == value)
                              .firstOrNull;
                          if (match != null) {
                            _functionalityController.text = match.description;
                          }
                        }
                      },
                    ),
                    _ProjectDropdownField<String>(
                      label: 'USER ROLE',
                      value: _selectedRole,
                      items: [
                        for (final role in _roles)
                          DropdownMenuItem<String>(
                            value: role,
                            child: Text(role),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedRole = value);
                        }
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'FUNCTIONALITY',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 8,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _functionalityController,
                            maxLines: 5,
                            style: const TextStyle(fontSize: 10, color: _text),
                            decoration: InputDecoration(
                              hintText:
                                  'Describe what the user needs to accomplish...',
                              hintStyle: const TextStyle(
                                color: _muted,
                                fontSize: 10,
                              ),
                              filled: true,
                              fillColor: _surface,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(9),
                                borderSide: const BorderSide(color: _border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(9),
                                borderSide: const BorderSide(color: _border),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _GradientButton(
                      label: _generating
                          ? 'Generating story...'
                          : 'Generate user story',
                      icon: Icons.auto_awesome,
                      onPressed: _generating ? null : _generateStory,
                    ),
                  ],
                ),
              );

              final previewCard = _GeneratedStoryCard(
                draft: _activeDraft,
                isSaved: _editingStoryId != null,
                generating: _generating,
                saving: _saving,
                checkedCriteria: _checkedCriteria,
                onToggleCriterion: (index, checked) {
                  setState(() {
                    if (checked) {
                      _checkedCriteria.add(index);
                    } else {
                      _checkedCriteria.remove(index);
                    }
                  });
                },
                onEdit: _editActiveDraft,
                onRegenerate: _generateStory,
                onApproveAndSave: _saveActiveStory,
              );

              return Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide) Expanded(flex: 8, child: formCard) else formCard,
                  SizedBox(width: wide ? 15 : 0, height: wide ? 0 : 15),
                  if (wide)
                    Expanded(flex: 12, child: previewCard)
                  else
                    previewCard,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardHeading(
                  title: 'Saved user stories (${_stories.length})',
                  subtitle:
                      'Click any story to view, edit, or approve changes.',
                ),
                const SizedBox(height: 14),
                if (_loadingProjectData)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_stories.isEmpty)
                  const Text(
                    'No saved user stories for this project yet. Generate one above and click Approve & save.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  )
                else
                  for (final story in _stories)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _editingStoryId == story.id
                            ? _purple.withValues(alpha: 0.14)
                            : _surface,
                        border: Border.all(
                          color: _editingStoryId == story.id
                              ? _purple
                              : _border,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectSavedStory(story),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          story.title,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      _Badge(story.status.toUpperCase()),
                                      const SizedBox(width: 6),
                                      _Badge('${story.storyPoints} pts'),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'As a ${story.persona}, I want to ${story.want}, so that ${story.benefit}.',
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 9,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Delete story',
                            onPressed: _saving
                                ? null
                                : () => _deleteStory(story),
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: _red,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ProjectDropdownField<T> extends StatelessWidget {
  const _ProjectDropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 8,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<T>(
            initialValue: value,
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
            items: items,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _GeneratedStoryCard extends StatelessWidget {
  const _GeneratedStoryCard({
    required this.draft,
    required this.isSaved,
    required this.generating,
    required this.saving,
    required this.checkedCriteria,
    required this.onToggleCriterion,
    required this.onEdit,
    required this.onRegenerate,
    required this.onApproveAndSave,
  });

  final UserStoryDraft? draft;
  final bool isSaved;
  final bool generating;
  final bool saving;
  final Set<int> checkedCriteria;
  final void Function(int index, bool checked) onToggleCriterion;
  final VoidCallback onEdit;
  final VoidCallback onRegenerate;
  final VoidCallback onApproveAndSave;

  @override
  Widget build(BuildContext context) {
    if (generating) {
      return const _FlowCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text(
                'Generating your user story with AI...',
                style: TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ),
      );
    }

    final story = draft;
    if (story == null) {
      return const _FlowCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Badge('AI STORY PREVIEW'),
              SizedBox(height: 10),
              Text(
                'No story selected yet',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 8),
              Text(
                'Describe the functionality on the left and click Generate user story, or select a saved story below.',
                style: TextStyle(color: _muted, fontSize: 10, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Badge(isSaved ? 'SAVED STORY' : 'AI GENERATED'),
          const SizedBox(height: 10),
          Text(
            story.title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: _text, fontSize: 13, height: 1.7),
              children: [
                const TextSpan(text: '“As a '),
                TextSpan(
                  text: story.persona,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: ', I want to '),
                TextSpan(
                  text: story.want,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: ', so that '),
                TextSpan(
                  text: story.benefit,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: '.”'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _Fact('PRIORITY', story.priority),
              _Fact('STORY POINTS', '${story.storyPoints} points'),
              _Fact('STATUS', story.status),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Acceptance criteria',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          for (var i = 0; i < story.acceptanceCriteria.length; i++)
            Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                value: checkedCriteria.contains(i),
                onChanged: (value) => onToggleCriterion(i, value ?? false),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: _purple,
                title: Text(
                  story.acceptanceCriteria[i],
                  style: const TextStyle(fontSize: 9),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 7,
            runSpacing: 7,
            children: [
              _SecondaryButton(
                label: 'Edit',
                onPressed: saving ? null : onEdit,
              ),
              _SecondaryButton(
                label: 'Regenerate',
                icon: Icons.sync,
                onPressed: (saving || generating) ? null : onRegenerate,
              ),
              _GradientButton(
                label: saving
                    ? 'Saving...'
                    : (isSaved ? 'Save changes' : 'Approve & save'),
                icon: Icons.check,
                onPressed: saving ? null : onApproveAndSave,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditUserStoryDialog extends StatefulWidget {
  const _EditUserStoryDialog({required this.initial});

  final UserStoryDraft initial;

  @override
  State<_EditUserStoryDialog> createState() => _EditUserStoryDialogState();
}

class _EditUserStoryDialogState extends State<_EditUserStoryDialog> {
  static const _priorities = ['High', 'Medium', 'Low'];
  static const _storyPointChoices = [1, 2, 3, 5, 8, 13, 21];

  late final TextEditingController _titleController;
  late final TextEditingController _personaController;
  late final TextEditingController _wantController;
  late final TextEditingController _benefitController;
  late final TextEditingController _criteriaController;
  late String _priority;
  late int _storyPoints;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial.title);
    _personaController = TextEditingController(text: widget.initial.persona);
    _wantController = TextEditingController(text: widget.initial.want);
    _benefitController = TextEditingController(text: widget.initial.benefit);
    _criteriaController = TextEditingController(
      text: widget.initial.acceptanceCriteria.join('\n'),
    );
    _priority = _priorities.contains(widget.initial.priority)
        ? widget.initial.priority
        : 'Medium';
    _storyPoints = _storyPointChoices.contains(widget.initial.storyPoints)
        ? widget.initial.storyPoints
        : 5;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _personaController.dispose();
    _wantController.dispose();
    _benefitController.dispose();
    _criteriaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _card,
      title: const Text('Edit user story', style: TextStyle(fontSize: 14)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _personaController,
                decoration: const InputDecoration(labelText: 'As a (persona)'),
              ),
              TextField(
                controller: _wantController,
                decoration: const InputDecoration(labelText: 'I want to'),
              ),
              TextField(
                controller: _benefitController,
                decoration: const InputDecoration(labelText: 'So that'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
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
              const SizedBox(height: 10),
              TextField(
                controller: _criteriaController,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Acceptance criteria (one per line)',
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
            final criteria = _criteriaController.text
                .split('\n')
                .map((line) => line.trim())
                .where((line) => line.isNotEmpty)
                .toList(growable: false);
            if (_titleController.text.trim().isEmpty ||
                _personaController.text.trim().isEmpty ||
                _wantController.text.trim().isEmpty ||
                _benefitController.text.trim().isEmpty ||
                criteria.isEmpty) {
              return;
            }
            Navigator.of(context).pop(
              widget.initial.copyWith(
                title: _titleController.text.trim(),
                persona: _personaController.text.trim(),
                want: _wantController.text.trim(),
                benefit: _benefitController.text.trim(),
                priority: _priority,
                storyPoints: _storyPoints,
                acceptanceCriteria: criteria,
              ),
            );
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
