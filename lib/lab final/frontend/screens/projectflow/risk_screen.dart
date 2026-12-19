part of '../projectflow_screens.dart';

class _RiskScreen extends StatefulWidget {
  const _RiskScreen({
    this.detection = false,
    required this.signedIn,
    required this.onLoadProjects,
    required this.onLoadRisks,
    required this.onAnalyzeRisks,
    required this.onCreateRisksBulk,
    required this.onCreateRisk,
    required this.onUpdateRisk,
    required this.onDeleteRisk,
    required this.onSignInRequired,
    required this.onNavigate,
  });

  final bool detection;
  final bool signedIn;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final Future<List<ProjectRisk>> Function(String) onLoadRisks;
  final Future<RiskAnalysisResult> Function(String) onAnalyzeRisks;
  final Future<List<ProjectRisk>> Function(String, List<RiskDraft>)
  onCreateRisksBulk;
  final Future<ProjectRisk> Function(String, RiskDraft) onCreateRisk;
  final Future<ProjectRisk> Function(String, String, RiskDraft) onUpdateRisk;
  final Future<void> Function(String, String) onDeleteRisk;
  final VoidCallback onSignInRequired;
  final ValueChanged<String> onNavigate;

  @override
  State<_RiskScreen> createState() => _RiskScreenState();
}

class _RiskScreenState extends State<_RiskScreen> {
  static const _severities = ['All', 'Critical', 'High', 'Medium', 'Low'];

  final List<ProjectPlan> _projects = [];
  List<ProjectRisk> _risks = [];
  RiskAnalysisResult? _analysis;
  String? _selectedProjectId;
  String _severityFilter = 'All';
  bool _loadingProjects = false;
  bool _loadingRisks = false;
  bool _analyzing = false;
  bool _working = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadProjects();
  }

  @override
  void didUpdateWidget(covariant _RiskScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadProjects();
  }

  List<ProjectRisk> get _filteredRisks {
    if (_severityFilter == 'All') return _risks;
    return _risks
        .where((risk) => risk.severity == _severityFilter)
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
        await _loadRisks(selectedId);
      } else {
        setState(() => _risks = []);
      }
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load projects: $error');
    } finally {
      if (mounted) setState(() => _loadingProjects = false);
    }
  }

  Future<void> _loadRisks(String projectId) async {
    setState(() {
      _loadingRisks = true;
      _errorMessage = null;
    });
    try {
      final risks = await widget.onLoadRisks(projectId);
      if (!mounted || _selectedProjectId != projectId) return;
      setState(() => _risks = risks);
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not load risks: $error');
    } finally {
      if (mounted) setState(() => _loadingRisks = false);
    }
  }

  Future<void> _runAiAnalysis() async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _analyzing = true;
      _errorMessage = null;
    });
    try {
      final result = await widget.onAnalyzeRisks(projectId);
      if (!mounted) return;
      setState(() => _analysis = result);
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not analyze project risks: $error');
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _saveDetectedRisks() async {
    final projectId = _selectedProjectId;
    final analysis = _analysis;
    if (projectId == null || analysis == null || analysis.risks.isEmpty) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final saved = await widget.onCreateRisksBulk(projectId, analysis.risks);
      if (!mounted) return;
      setState(() {
        _risks = [...saved, ..._risks];
        _analysis = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${saved.length} AI-detected risks.')),
      );
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not save detected risks: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openCreateRiskDialog() async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final draft = await showDialog<RiskDraft>(
      context: context,
      builder: (context) => const _RiskEditorDialog(
        title: 'Add risk',
        initial: RiskDraft(
          title: '',
          description: '',
          probability: 'Medium',
          impact: 'Medium',
          severity: 'Medium',
          owner: 'Engineering',
        ),
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final created = await widget.onCreateRisk(projectId, draft);
      if (!mounted) return;
      setState(() => _risks = [created, ..._risks]);
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not add risk: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openEditRiskDialog(ProjectRisk risk) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    final draft = await showDialog<RiskDraft>(
      context: context,
      builder: (context) =>
          _RiskEditorDialog(title: 'Edit risk', initial: risk.toDraft()),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.onUpdateRisk(projectId, risk.id, draft);
      if (!mounted) return;
      setState(() {
        _risks = _risks
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not update risk: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteRisk(ProjectRisk risk) async {
    final projectId = _selectedProjectId;
    if (projectId == null) return;
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      await widget.onDeleteRisk(projectId, risk.id);
      if (!mounted) return;
      setState(() {
        _risks = _risks
            .where((item) => item.id != risk.id)
            .toList(growable: false);
      });
    } on RisksApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on ProjectStoreApiException catch (error) {
      _handleSignInOrError(error.message, error.requiresSignIn);
    } on Exception catch (error) {
      _showError('Could not delete risk: $error');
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
          _PageHeader(
            title: widget.detection ? 'AI Risk Detection' : 'Risk Analysis',
            subtitle: widget.detection
                ? 'AI analyzes scope, schedule, dependencies, and team capacity.'
                : 'Monitor exposure and act before risks impact delivery.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to track and analyze project risks',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Risks and AI risk detection are scoped to your saved workspace projects.',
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

    final totalCount = _risks.length;
    final criticalCount = _risks
        .where((r) => r.severity == 'Critical' && r.status != 'Resolved')
        .length;
    final highCount = _risks
        .where((r) => r.severity == 'High' && r.status != 'Resolved')
        .length;
    final resolvedCount = _risks.where((r) => r.status == 'Resolved').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: widget.detection ? 'AI Risk Detection' : 'Risk Analysis',
          subtitle: widget.detection
              ? 'AI analyzes scope, schedule, dependencies, and team capacity.'
              : 'Monitor exposure and act before risks impact delivery.',
          action: _selectedProjectId == null
              ? null
              : (widget.detection
                    ? (_analyzing ? 'Analyzing...' : 'Analyze project')
                    : 'Add risk'),
          onAction: _selectedProjectId == null || _analyzing || _working
              ? null
              : (widget.detection ? _runAiAnalysis : _openCreateRiskDialog),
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
                  'Create a project plan first so you can track and analyze delivery risks.',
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
                    setState(() {
                      _selectedProjectId = value;
                      _analysis = null;
                    });
                    _loadRisks(value);
                  },
                ),
              ),
              if (!widget.detection)
                _SecondaryButton(
                  label: _analyzing ? 'Analyzing...' : 'Run AI risk detection',
                  icon: Icons.auto_awesome,
                  onPressed: _analyzing || _working ? null : _runAiAnalysis,
                )
              else
                _SecondaryButton(
                  label: 'Add risk manually',
                  icon: Icons.add,
                  onPressed: _working ? null : _openCreateRiskDialog,
                ),
            ],
          ),
          const SizedBox(height: 16),
          _StatsRow(
            items: [
              _MetricData(
                'Total risks',
                totalCount.toString().padLeft(2, '0'),
                'Tracked in project',
                Icons.shield_outlined,
                _purple,
              ),
              _MetricData(
                'Critical',
                criticalCount.toString().padLeft(2, '0'),
                'Needs action',
                Icons.notifications_none,
                _red,
              ),
              _MetricData(
                'High risk',
                highCount.toString().padLeft(2, '0'),
                'Active exposure',
                Icons.bar_chart,
                _amber,
              ),
              _MetricData(
                'Resolved',
                resolvedCount.toString().padLeft(2, '0'),
                'Mitigated & closed',
                Icons.check_circle_outline,
                _green,
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 780;
              final matrix = _RiskMatrixCard(risks: _risks);
              final recommendation = _RiskRecommendation(
                analysis: _analysis,
                analyzing: _analyzing,
                saving: _working,
                onAnalyze: _runAiAnalysis,
                onSaveDetected: _saveDetectedRisks,
              );
              return Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide) Expanded(flex: 15, child: matrix) else matrix,
                  SizedBox(width: wide ? 14 : 0, height: wide ? 0 : 14),
                  if (wide)
                    Expanded(flex: 8, child: recommendation)
                  else
                    recommendation,
                ],
              );
            },
          ),
          if (_analysis != null) ...[
            const SizedBox(height: 14),
            _FlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardHeading(
                    title: 'AI-detected risk drafts (${_analysis!.risks.length})',
                    subtitle: 'Review and save these detected risks to your project.',
                    trailing: _GradientButton(
                      label: _working ? 'Saving...' : 'Save all detected risks',
                      icon: Icons.check,
                      onPressed: _working ? null : _saveDetectedRisks,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final draft in _analysis!.risks)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _surface,
                        border: Border.all(color: _border),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  draft.title,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              _Badge(
                                draft.severity,
                                color: draft.severity == 'Critical'
                                    ? _red
                                    : draft.severity == 'High'
                                    ? _amber
                                    : _green,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            draft.description,
                            style: const TextStyle(color: _muted, fontSize: 9),
                          ),
                          if (draft.mitigation.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Mitigation: ${draft.mitigation}',
                              style: const TextStyle(color: _cyan, fontSize: 8),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_loadingRisks)
            const _FlowCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              ),
            )
          else
            _RiskTable(
              risks: _filteredRisks,
              severityFilter: _severityFilter,
              severities: _severities,
              onFilterChanged: (value) =>
                  setState(() => _severityFilter = value),
              onEdit: _openEditRiskDialog,
              onDelete: _deleteRisk,
            ),
        ],
      ],
    );
  }
}

class _RiskMatrixCard extends StatelessWidget {
  const _RiskMatrixCard({required this.risks});

  final List<ProjectRisk> risks;

  static const _levels = ['High', 'Medium', 'Low'];
  static const _impacts = ['Low', 'Medium', 'High'];

  @override
  Widget build(BuildContext context) {
    final openRisks = risks.where((r) => r.status != 'Resolved').toList();
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeading(
            title: 'Risk severity matrix',
            subtitle: 'Probability × business impact (open risks)',
          ),
          const SizedBox(height: 16),
          Center(
            child: Column(
              children: [
                for (var y = 0; y < 3; y++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 48,
                        child: Text(
                          _levels[y],
                          style: const TextStyle(color: _muted, fontSize: 8),
                        ),
                      ),
                      for (var x = 0; x < 3; x++)
                        Builder(
                          builder: (context) {
                            final prob = _levels[y];
                            final impact = _impacts[x];
                            final count = openRisks
                                .where(
                                  (r) =>
                                      r.probability == prob &&
                                      r.impact == impact,
                                )
                                .length;
                            final score = (2 - y) + x;
                            final cellColor = [
                              _green.withValues(alpha: 0.18),
                              const Color(0xFF84CC16).withValues(alpha: 0.18),
                              _amber.withValues(alpha: 0.2),
                              const Color(0xFFF97316).withValues(alpha: 0.22),
                              _red.withValues(alpha: 0.24),
                            ][score];
                            return Container(
                              width: 72,
                              height: 44,
                              margin: const EdgeInsets.all(3),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cellColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: count > 0
                                  ? CircleAvatar(
                                      radius: 11,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      child: Text(
                                        '$count',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    )
                                  : null,
                            );
                          },
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                const _Eyebrow('BUSINESS IMPACT (LOW → HIGH)'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskRecommendation extends StatelessWidget {
  const _RiskRecommendation({
    required this.analysis,
    required this.analyzing,
    required this.saving,
    required this.onAnalyze,
    required this.onSaveDetected,
  });

  final RiskAnalysisResult? analysis;
  final bool analyzing;
  final bool saving;
  final VoidCallback onAnalyze;
  final VoidCallback onSaveDetected;

  @override
  Widget build(BuildContext context) {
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
          const SizedBox(height: 12),
          const _Badge('AI RECOMMENDATION'),
          const SizedBox(height: 12),
          Text(
            analysis?.recommendationTitle ??
                'Run AI risk detection on this project',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 9),
          Text(
            analysis?.recommendationSummary ??
                'Analyze your project brief with AI to surface critical delivery risks and concrete mitigation steps.',
            style: const TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SecondaryButton(
                label: analyzing ? 'Analyzing...' : 'Analyze project',
                icon: Icons.auto_awesome,
                onPressed: analyzing || saving ? null : onAnalyze,
              ),
              if (analysis != null)
                _GradientButton(
                  label: saving ? 'Saving...' : 'Save detected risks',
                  icon: Icons.check,
                  onPressed: saving ? null : onSaveDetected,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RiskTable extends StatelessWidget {
  const _RiskTable({
    required this.risks,
    required this.severityFilter,
    required this.severities,
    required this.onFilterChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final List<ProjectRisk> risks;
  final String severityFilter;
  final List<String> severities;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<ProjectRisk> onEdit;
  final ValueChanged<ProjectRisk> onDelete;

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeading(
            title: 'Identified risks (${risks.length})',
            subtitle: 'Click any risk to edit mitigation or mark resolved.',
            trailing: SizedBox(
              width: 125,
              child: DropdownButtonFormField<String>(
                initialValue: severityFilter,
                isExpanded: true,
                dropdownColor: _card,
                style: const TextStyle(fontSize: 9, color: _text),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _border),
                  ),
                ),
                items: [
                  for (final s in severities)
                    DropdownMenuItem(
                      value: s,
                      child: Text(s == 'All' ? 'All severities' : s),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) onFilterChanged(v);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (risks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No risks recorded yet. Click Add risk or Run AI risk detection.',
                style: TextStyle(color: _muted, fontSize: 10),
              ),
            )
          else
            for (final risk in risks)
              InkWell(
                onTap: () => onEdit(risk),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 58),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: _border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              risk.title,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              risk.description,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 8,
                              ),
                            ),
                            if (risk.mitigation.isNotEmpty)
                              Text(
                                'Mitigation: ${risk.mitigation}',
                                style: const TextStyle(
                                  color: _cyan,
                                  fontSize: 7,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${risk.probability} / ${risk.impact}',
                          style: const TextStyle(fontSize: 8),
                        ),
                      ),
                      Expanded(
                        child: _Badge(
                          risk.severity,
                          color: risk.severity == 'Critical'
                              ? _red
                              : risk.severity == 'High'
                              ? _amber
                              : _green,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${risk.owner} · ${risk.status}',
                          style: const TextStyle(color: _muted, fontSize: 8),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete risk',
                        onPressed: () => onDelete(risk),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: _red,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _RiskEditorDialog extends StatefulWidget {
  const _RiskEditorDialog({required this.title, required this.initial});

  final String title;
  final RiskDraft initial;

  @override
  State<_RiskEditorDialog> createState() => _RiskEditorDialogState();
}

class _RiskEditorDialogState extends State<_RiskEditorDialog> {
  static const _levels = ['Low', 'Medium', 'High'];
  static const _severities = ['Low', 'Medium', 'High', 'Critical'];
  static const _statuses = ['Open', 'Mitigating', 'Resolved'];

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _ownerController;
  late final TextEditingController _mitigationController;
  late String _probability;
  late String _impact;
  late String _severity;
  late String _status;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial.title);
    _descriptionController = TextEditingController(
      text: widget.initial.description,
    );
    _ownerController = TextEditingController(text: widget.initial.owner);
    _mitigationController = TextEditingController(
      text: widget.initial.mitigation,
    );
    _probability = _levels.contains(widget.initial.probability)
        ? widget.initial.probability
        : 'Medium';
    _impact = _levels.contains(widget.initial.impact)
        ? widget.initial.impact
        : 'Medium';
    _severity = _severities.contains(widget.initial.severity)
        ? widget.initial.severity
        : 'Medium';
    _status = _statuses.contains(widget.initial.status)
        ? widget.initial.status
        : 'Open';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _ownerController.dispose();
    _mitigationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _card,
      title: Text(widget.title, style: const TextStyle(fontSize: 14)),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Risk title'),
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
                      initialValue: _probability,
                      dropdownColor: _card,
                      decoration: const InputDecoration(
                        labelText: 'Probability',
                      ),
                      items: [
                        for (final l in _levels)
                          DropdownMenuItem(value: l, child: Text(l)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _probability = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _impact,
                      dropdownColor: _card,
                      decoration: const InputDecoration(labelText: 'Impact'),
                      items: [
                        for (final l in _levels)
                          DropdownMenuItem(value: l, child: Text(l)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _impact = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _severity,
                      dropdownColor: _card,
                      decoration: const InputDecoration(labelText: 'Severity'),
                      items: [
                        for (final s in _severities)
                          DropdownMenuItem(value: s, child: Text(s)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _severity = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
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
                ],
              ),
              TextField(
                controller: _ownerController,
                decoration: const InputDecoration(
                  labelText: 'Owner (e.g. Engineering, Product, QA)',
                ),
              ),
              TextField(
                controller: _mitigationController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Mitigation plan (optional)',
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
            if (_titleController.text.trim().isEmpty ||
                _descriptionController.text.trim().isEmpty ||
                _ownerController.text.trim().isEmpty) {
              return;
            }
            Navigator.of(context).pop(
              RiskDraft(
                title: _titleController.text.trim(),
                description: _descriptionController.text.trim(),
                probability: _probability,
                impact: _impact,
                severity: _severity,
                owner: _ownerController.text.trim(),
                mitigation: _mitigationController.text.trim(),
                status: _status,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
