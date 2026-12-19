part of '../projectflow_screens.dart';

class _AnalyticsScreen extends StatefulWidget {
  const _AnalyticsScreen({
    this.sprint = false,
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadAnalytics,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool sprint;
  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<ProjectAnalytics> Function(String) onLoadAnalytics;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<_AnalyticsScreen> {
  final List<ProjectPlan> _projects = [];
  String? _selectedProjectId;
  ProjectAnalytics? _analytics;
  bool _loadingProjects = false;
  bool _loadingAnalytics = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _AnalyticsScreen oldWidget) {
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
        await _loadAnalytics(selectedId);
      } else {
        setState(() => _analytics = null);
      }
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on AnalyticsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _loadAnalytics(String projectId) async {
    setState(() {
      _loadingAnalytics = true;
      _errorMessage = null;
    });
    try {
      final data = await widget.onLoadAnalytics(projectId);
      if (!mounted || _selectedProjectId != projectId) return;
      setState(() => _analytics = data);
    } on AnalyticsApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load analytics: $error');
    } finally {
      if (mounted) setState(() => _loadingAnalytics = false);
    }
  }

  Future<void> _copyReport() async {
    final analytics = _analytics;
    if (analytics == null) return;
    await Clipboard.setData(ClipboardData(text: analytics.toMarkdownReport()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Analytics report copied to clipboard.')),
    );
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
          _PageHeader(
            title: widget.sprint ? 'Sprint Report' : 'Project Analytics',
            subtitle: widget.sprint
                ? 'A clear view of outcomes, velocity, and opportunities to improve.'
                : 'Understand delivery performance and turn project data into action.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to view live analytics',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Analytics aggregate tasks, sprints, risks, and requirements from your workspace.',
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

    final analytics = _analytics;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: widget.sprint ? 'Sprint Report' : 'Project Analytics',
          subtitle: widget.sprint
              ? 'A clear view of outcomes, velocity, and opportunities to improve.'
              : 'Understand delivery performance and turn project data into action.',
          action: analytics != null
              ? (widget.sprint ? 'Export report' : 'Copy report')
              : null,
          onAction: analytics != null ? _copyReport : null,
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
                  'Create a project plan first to track delivery analytics and sprint reports.',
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
                    _loadAnalytics(value);
                  },
                ),
              ),
              _SecondaryButton(
                label: 'Refresh',
                icon: Icons.refresh,
                onPressed: _loadingAnalytics || _selectedProjectId == null
                    ? null
                    : () => _loadAnalytics(_selectedProjectId!),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loadingAnalytics || analytics == null)
            const _FlowCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
            )
          else ...[
            _StatsRow(
              items: [
                _MetricData(
                  widget.sprint ? 'Sprint completion' : 'Project completion',
                  '${analytics.completionPercent}%',
                  '${analytics.completedTasks}/${analytics.totalTasks} tasks',
                  Icons.bar_chart,
                  _purple,
                ),
                _MetricData(
                  'Story points',
                  '${analytics.completedStoryPoints}/${analytics.totalStoryPoints}',
                  '${analytics.totalUserStories} stories · ${analytics.totalRequirements} reqs',
                  Icons.people_outline,
                  _green,
                ),
                _MetricData(
                  'Avg. velocity',
                  '${analytics.avgVelocity}',
                  '${analytics.totalSprints} sprint(s)',
                  Icons.sync,
                  _cyan,
                ),
                _MetricData(
                  'Health score',
                  '${analytics.healthScore}',
                  analytics.healthLabel,
                  Icons.shield_outlined,
                  analytics.healthScore >= 80
                      ? _green
                      : analytics.healthScore >= 60
                      ? _amber
                      : _red,
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final wide = width >= 850;
                final half = (width - 14) / 2;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: wide ? half + 7 : width,
                      child: _CompletionTrendCard(
                        sprints: analytics.sprintSummaries,
                      ),
                    ),
                    SizedBox(
                      width: wide ? half - 7 : width,
                      child: _InsightCard(analytics: analytics),
                    ),
                    SizedBox(
                      width: wide ? half : width,
                      child: _VelocityCard(analytics: analytics),
                    ),
                    SizedBox(
                      width: wide ? half : width,
                      child: _WorkloadCard(workload: analytics.workload),
                    ),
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

class _CompletionTrendCard extends StatelessWidget {
  const _CompletionTrendCard({required this.sprints});

  final List<SprintAnalyticsSummary> sprints;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(
            title: 'Completion trend',
            subtitle: 'Planned vs completed story points by sprint',
          ),
          const SizedBox(height: 16),
          if (sprints.isEmpty)
            const SizedBox(
              height: 160,
              child: Center(
                child: Text(
                  'No sprints recorded yet. Plan a sprint to see planned vs completed trends.',
                  style: TextStyle(color: _muted, fontSize: 10),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else ...[
            SizedBox(height: 180, child: _BarChart(sprints: sprints)),
            const SizedBox(height: 10),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendDot(color: _purple, label: 'Planned'),
                SizedBox(width: 16),
                _LegendDot(color: _cyan, label: 'Completed'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.sprints});

  final List<SprintAnalyticsSummary> sprints;

  @override
  Widget build(BuildContext context) {
    final maxPoints = sprints.fold<int>(1, (maxVal, item) {
      final candidate = item.plannedPoints > item.completedPoints
          ? item.plannedPoints
          : item.completedPoints;
      return candidate > maxVal ? candidate : maxVal;
    });
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final sprint in sprints)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: FractionallySizedBox(
                            heightFactor: (sprint.plannedPoints / maxPoints)
                                .clamp(0.08, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: _purple,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: FractionallySizedBox(
                            heightFactor: (sprint.completedPoints / maxPoints)
                                .clamp(0.05, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              decoration: BoxDecoration(
                                color: _cyan.withValues(alpha: 0.7),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sprint.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 7),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.analytics});

  final ProjectAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final badgeColor = analytics.criticalRisks > 0
        ? _red
        : analytics.totalTasks == 0
        ? _amber
        : _green;
    return _FlowCard(
      gradient: const RadialGradient(
        center: Alignment.topRight,
        radius: 1.3,
        colors: [Color(0xFF292149), _card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _AiOrb(size: 42),
          const SizedBox(height: 14),
          Text(
            analytics.insightTitle,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            analytics.insightSummary,
            style: const TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          const SizedBox(height: 14),
          _Badge(analytics.insightBadge, color: badgeColor),
        ],
      ),
    );
  }
}

class _VelocityCard extends StatelessWidget {
  const _VelocityCard({required this.analytics});

  final ProjectAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Velocity',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                '${analytics.avgVelocity}',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 9),
              _Badge('${analytics.openRisks} open risks', color: _cyan),
            ],
          ),
          const SizedBox(height: 10),
          const SizedBox(height: 80, child: _SimpleLineChart(color: _cyan)),
        ],
      ),
    );
  }
}

class _WorkloadCard extends StatelessWidget {
  const _WorkloadCard({required this.workload});

  final List<WorkloadEntry> workload;

  static const _palette = [_purple, _cyan, _green, _amber, Color(0xFFEC4899)];

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Workload distribution',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          if (workload.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Text(
                'No assigned tasks yet.',
                style: TextStyle(color: _muted, fontSize: 9),
              ),
            )
          else
            for (var i = 0; i < workload.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            workload[i].label,
                            style: const TextStyle(color: _muted, fontSize: 9),
                          ),
                        ),
                        Text(
                          '${workload[i].points} pts (${workload[i].percent}%)',
                          style: const TextStyle(fontSize: 8),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _Progress(
                      value: (workload[i].percent / 100).clamp(0.0, 1.0),
                      color: _palette[i % _palette.length],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
