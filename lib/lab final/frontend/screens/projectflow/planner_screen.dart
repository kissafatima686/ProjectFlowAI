part of '../projectflow_screens.dart';

class _PlannerScreen extends StatefulWidget {
  const _PlannerScreen({
    required this.signedIn,
    required this.onGeneratePlan,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool signedIn;
  final Future<void> Function(ProjectBrief, PlannerProgressCallback)
  onGeneratePlan;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<_PlannerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(
    text: 'ProjectFlow Mobile Application',
  );
  final _descriptionController = TextEditingController(
    text: 'Build a cross-platform mobile application for our project management platform. The app should let teams manage tasks, track sprint progress, collaborate in real time, and get AI-powered recommendations.',
  );
  final _objectivesController = TextEditingController(
    text: 'Launch a stable MVP, achieve a 4.5+ app store rating, and reduce mobile task completion time by 30%.',
  );
  final _technologiesController = TextEditingController(text: 'Flutter, Dart');
  String _projectType = 'Software development';
  String _duration = '3–6 months';
  String _teamSize = '6–10 people';
  String _deliveryApproach = 'Agile / Scrum';
  bool _generating = false;
  String? _errorMessage;
  bool _incompleteProjectAvailable = false;
  PlannerGenerationProgress? _progress;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _objectivesController.dispose();
    _technologiesController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _generating = true;
      _errorMessage = null;
      _incompleteProjectAvailable = false;
      _progress = null;
    });
    final brief = ProjectBrief(
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      projectType: _projectType,
      estimatedDuration: _duration,
      teamSize: _teamSize,
      deliveryApproach: _deliveryApproach,
      objectives: _objectivesController.text.trim(),
      technologies: _technologiesController.text
          .split(',')
          .map((technology) => technology.trim())
          .where((technology) => technology.isNotEmpty)
          .toList(growable: false),
    );

    try {
      await widget.onGeneratePlan(brief, (progress) {
        if (mounted) setState(() => _progress = progress);
      });
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _errorMessage = error.message.toString());
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
      } else if (mounted) {
        setState(() {
          _errorMessage = error.message;
          _incompleteProjectAvailable = error.projectId != null;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not create plan: $error');
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PageHeader(
          title: 'AI Project Planner',
          subtitle: 'Turn a product idea into an actionable, intelligent project plan in minutes.',
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final showSidePanel = constraints.maxWidth >= 900;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: showSidePanel ? 17 : 1,
                  child: _PlannerForm(
                    formKey: _formKey,
                    generating: _generating,
                    errorMessage: _errorMessage,
                    incompleteProjectAvailable: _incompleteProjectAvailable,
                    signedIn: widget.signedIn,
                    progress: _progress,
                    nameController: _nameController,
                    descriptionController: _descriptionController,
                    objectivesController: _objectivesController,
                    technologiesController: _technologiesController,
                    projectType: _projectType,
                    duration: _duration,
                    teamSize: _teamSize,
                    deliveryApproach: _deliveryApproach,
                    onProjectTypeChanged: (value) {
                      if (value != null) setState(() => _projectType = value);
                    },
                    onDurationChanged: (value) {
                      if (value != null) setState(() => _duration = value);
                    },
                    onTeamSizeChanged: (value) {
                      if (value != null) setState(() => _teamSize = value);
                    },
                    onDeliveryApproachChanged: (value) {
                      if (value != null) {
                        setState(() => _deliveryApproach = value);
                      }
                    },
                    onGenerate: _generate,
                    onOpenProjects: () => widget.onNavigate('My Projects'),
                  ),
                ),
                if (showSidePanel) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 8,
                    child: _PlannerTipPanel(signedIn: widget.signedIn),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PlannerForm extends StatelessWidget {
  const _PlannerForm({
    required this.formKey,
    required this.generating,
    required this.errorMessage,
    required this.incompleteProjectAvailable,
    required this.signedIn,
    required this.progress,
    required this.nameController,
    required this.descriptionController,
    required this.objectivesController,
    required this.technologiesController,
    required this.projectType,
    required this.duration,
    required this.teamSize,
    required this.deliveryApproach,
    required this.onProjectTypeChanged,
    required this.onDurationChanged,
    required this.onTeamSizeChanged,
    required this.onDeliveryApproachChanged,
    required this.onGenerate,
    required this.onOpenProjects,
  });

  final GlobalKey<FormState> formKey;
  final bool generating;
  final String? errorMessage;
  final bool incompleteProjectAvailable;
  final bool signedIn;
  final PlannerGenerationProgress? progress;
  final TextEditingController nameController;
  final TextEditingController descriptionController;
  final TextEditingController objectivesController;
  final TextEditingController technologiesController;
  final String projectType;
  final String duration;
  final String teamSize;
  final String deliveryApproach;
  final ValueChanged<String?> onProjectTypeChanged;
  final ValueChanged<String?> onDurationChanged;
  final ValueChanged<String?> onTeamSizeChanged;
  final ValueChanged<String?> onDeliveryApproachChanged;
  final VoidCallback onGenerate;
  final VoidCallback onOpenProjects;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: _FlowCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _AiHeading(
              title: 'Tell us what you’re building',
              subtitle: 'Describe the project and its goals to create a structured plan.',
            ),
            const SizedBox(height: 20),
            _LabeledField(
              label: 'PROJECT NAME',
              controller: nameController,
              validator: _requiredField,
            ),
            _LabeledField(
              label: 'PROJECT DESCRIPTION',
              controller: descriptionController,
              maxLines: 5,
              validator: _requiredField,
            ),
            _PlannerDropdownRow(
              left: _LabeledDropdown(
                label: 'PROJECT TYPE',
                value: projectType,
                options: ['Software development', 'Marketing campaign'],
                onChanged: onProjectTypeChanged,
              ),
              right: _LabeledDropdown(
                label: 'ESTIMATED DURATION',
                value: duration,
                options: ['1–3 months', '3–6 months'],
                onChanged: onDurationChanged,
              ),
            ),
            _PlannerDropdownRow(
              left: _LabeledDropdown(
                label: 'TEAM SIZE',
                value: teamSize,
                options: ['1–5 people', '6–10 people', '11–25 people'],
                onChanged: onTeamSizeChanged,
              ),
              right: _LabeledDropdown(
                label: 'DELIVERY APPROACH',
                value: deliveryApproach,
                options: ['Agile / Scrum', 'Kanban'],
                onChanged: onDeliveryApproachChanged,
              ),
            ),
            _LabeledField(
              label: 'TECHNOLOGY STACK (comma-separated)',
              controller: technologiesController,
            ),
            _LabeledField(
              label: 'PROJECT OBJECTIVES',
              controller: objectivesController,
              maxLines: 3,
              validator: _requiredField,
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 4),
              Text(
                errorMessage!,
                style: const TextStyle(color: _red, fontSize: 10),
              ),
              if (incompleteProjectAvailable) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: onOpenProjects,
                    child: const Text('Open My Projects to resume'),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 20),
            _GradientButton(
              label: generating
                  ? 'Building your project plan...'
                  : signedIn
                  ? 'Generate AI Project Plan'
                  : 'Create Demo Draft',
              icon: Icons.auto_awesome,
              onPressed: generating ? null : onGenerate,
            ),
            if (generating) ...[
              const SizedBox(height: 14),
              _GenerationMessage(
                message: signedIn
                    ? progress == null
                          ? 'Connecting to the AI planner...'
                          : 'Phase ${progress!.completedPhases}/${progress!.totalPhases}: ${progress!.message}'
                    : 'Building a local example. No AI API call is made.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? _requiredField(String? value) {
    if (value == null || value.trim().isEmpty) return 'This field is required.';
    return null;
  }
}

class _PlannerTipPanel extends StatelessWidget {
  const _PlannerTipPanel({required this.signedIn});

  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      padding: const EdgeInsets.all(24),
      gradient: const RadialGradient(
        center: Alignment.topCenter,
        radius: 1.2,
        colors: [Color(0xFF292149), _surface],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: _AiOrb(size: 90)),
          const SizedBox(height: 24),
          _Badge(
            signedIn ? 'AI PLAN · SAVED TO FIREBASE' : 'LOCAL DEMO DRAFT',
            color: signedIn ? _green : _amber,
          ),
          const SizedBox(height: 14),
          const Text(
            'Great plans start with clarity.',
            style: TextStyle(
              fontSize: 21,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            signedIn
                ? 'Your verified account sends the brief to the AI service. Generated phases are saved to Firebase as they arrive.'
                : 'Explore the Planner with a local example. Sign in with a verified Firebase account to generate and save an AI plan.',
            style: TextStyle(color: _muted, fontSize: 9, height: 1.65),
          ),
          const SizedBox(height: 22),
          const _Capability('Requirements & user stories'),
          const _Capability('Phases, tasks & milestones'),
          const _Capability('Resource allocation'),
          const _Capability('Risk identification'),
          const _Capability('Realistic delivery timeline'),
          const SizedBox(height: 20),
          const _AiTip(),
        ],
      ),
    );
  }
}
