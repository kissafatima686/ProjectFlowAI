import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test_app/projectflow_ai/application/analytics_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/assistant_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/auth_profile_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/dashboard_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_plan_generator.dart';
import 'package:flutter_test_app/projectflow_ai/application/requirements_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_store_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/risks_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/settings_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/sprints_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/tasks_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/team_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/user_stories_api.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_plan.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_requirement.dart';

import 'projectflow_auth.dart';
import 'screens/projectflow_screens.dart';

part 'overview_screen.dart';

const _background = Color(0xFF090B16);
const _sidebarBackground = Color(0xFF0D1020);
const _card = Color(0xFF171B30);
const _cardBorder = Color(0x2223344D);
const _foreground = Color(0xFFF8FAFC);
const _muted = Color(0xFF94A3B8);
const _purple = Color(0xFF8B5CF6);
const _indigo = Color(0xFF6366F1);
const _cyan = Color(0xFF22D3EE);
const _pink = Color(0xFFEC4899);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

const _navigationItems = <_NavigationItem>[
  _NavigationItem('Overview', Icons.grid_view_rounded),
  _NavigationItem('My Projects', Icons.folder_open_outlined),
  _NavigationItem('AI Project Planner', Icons.auto_awesome_outlined),
  _NavigationItem('Requirements', Icons.description_outlined),
  _NavigationItem('Tasks', Icons.check_circle_outline_rounded),
  _NavigationItem('User Stories', Icons.menu_book_outlined),
  _NavigationItem('Risk Analysis', Icons.shield_outlined),
  _NavigationItem('Sprints', Icons.sync_rounded),
  _NavigationItem('Reports', Icons.bar_chart_rounded),
  _NavigationItem('Team Members', Icons.people_outline_rounded),
  _NavigationItem('Settings', Icons.settings_outlined),
];

String _screenForNavigation(String destination) => switch (destination) {
  'Requirements' => 'Requirements Management',
  'Tasks' => 'Task Management Dashboard',
  'User Stories' => 'User Stories Generator',
  'Risk Analysis' => 'Risk Analysis Dashboard',
  'Sprints' => 'Sprint Dashboard',
  'Reports' => 'Project Analytics',
  'Team Members' => 'Team Management',
  _ => destination,
};

String _navigationForScreen(String screen) => switch (screen) {
  'AI-Generated Project Plan' => 'AI Project Planner',
  'Requirements Management' || 'Acceptance Criteria' => 'Requirements',
  'Task Management Dashboard' || 'Task Details' => 'Tasks',
  'User Stories Generator' => 'User Stories',
  'Risk Analysis Dashboard' || 'AI Risk Detection' => 'Risk Analysis',
  'Sprint Dashboard' || 'Sprint Planning' || 'Sprint Reports' => 'Sprints',
  'Project Analytics' || 'Report Generation' => 'Reports',
  'Team Management' => 'Team Members',
  'Notifications' || 'Settings' => 'Settings',
  _ => screen,
};

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarCollapsed = false;
  bool _isAuthenticated = false;
  String _screen = 'Overview';
  ProjectPlan? _generatedPlan;
  final ProjectPlanGenerator _planGenerator = const LocalProjectPlanGenerator();
  final AuthProfileApi _authProfileApi = AuthProfileApi();
  final DashboardApi _dashboardApi = DashboardApi();
  final ProjectStoreApi _projectStoreApi = ProjectStoreApi();
  final RequirementsApi _requirementsApi = RequirementsApi();
  final TeamApi _teamApi = TeamApi();
  final UserStoriesApi _userStoriesApi = UserStoriesApi();
  final TasksApi _tasksApi = TasksApi();
  final RisksApi _risksApi = RisksApi();
  final SprintsApi _sprintsApi = SprintsApi();
  final AnalyticsApi _analyticsApi = AnalyticsApi();
  final AssistantApi _assistantApi = AssistantApi();
  final SettingsApi _settingsApi = SettingsApi();
  DashboardOverview? _dashboardOverview;
  String? _dashboardError;
  bool _dashboardLoading = false;
  String? _pendingInvitationId;
  String? _pendingInvitationToken;

  @override
  void initState() {
    super.initState();
    final parameters = Uri.base.queryParameters;
    _pendingInvitationId = parameters['workspace_invitation'];
    _pendingInvitationToken = parameters['workspace_token'];
  }

  bool get _hasVerifiedUser =>
      Firebase.apps.isNotEmpty &&
      (FirebaseAuth.instance.currentUser?.emailVerified ?? false);

  Future<void> _saveOnboarding(AuthOnboardingProfile profile) async {
    if (Firebase.apps.isEmpty) {
      throw const AuthProfileApiException(
        'Firebase is not configured for this platform.',
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const AuthProfileApiException(
        'Please sign in again before saving your workspace.',
      );
    }
    await user.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;
    if (refreshedUser == null || !refreshedUser.emailVerified) {
      throw const AuthProfileApiException(
        'Verify your email address before continuing.',
      );
    }
    final token = await refreshedUser.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw const AuthProfileApiException(
        'Your sign-in session expired. Please sign in again.',
      );
    }
    await _authProfileApi.saveOnboarding(idToken: token, profile: profile);
  }

  Future<bool> _hasCompletedOnboarding() async {
    if (Firebase.apps.isEmpty) {
      throw const AuthProfileApiException(
        'Firebase is not configured for this platform.',
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      throw const AuthProfileApiException(
        'Verify your email address before continuing.',
      );
    }
    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw const AuthProfileApiException(
        'Your sign-in session expired. Please sign in again.',
      );
    }
    return _authProfileApi.hasCompletedOnboarding(idToken: token);
  }

  Future<String> _projectIdToken() async {
    if (Firebase.apps.isEmpty) {
      throw const ProjectStoreApiException(
        'Firebase is not configured for this platform.',
        requiresSignIn: true,
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      throw const ProjectStoreApiException(
        'Sign in with a verified account to access your projects.',
        requiresSignIn: true,
      );
    }
    String? token;
    try {
      token = await user.getIdToken();
    } on FirebaseAuthException catch (error) {
      throw ProjectStoreApiException(
        error.message ?? 'Your sign-in session expired. Please sign in again.',
        requiresSignIn: true,
      );
    }
    if (token == null || token.isEmpty) {
      throw const ProjectStoreApiException(
        'Your sign-in session expired. Please sign in again.',
        requiresSignIn: true,
      );
    }
    return token;
  }

  Future<List<ProjectPlan>> _loadProjects() async =>
      _projectStoreApi.listProjects(await _projectIdToken());

  Future<void> _setProjectArchived(String projectId, bool archived) async {
    await _projectStoreApi.setArchived(
      projectId,
      await _projectIdToken(),
      archived: archived,
    );
  }

  Future<void> _deleteProject(String projectId) async {
    await _projectStoreApi.deleteProject(projectId, await _projectIdToken());
  }

  Future<ProjectPlan> _resumeProject(String projectId) async =>
      _projectStoreApi.resumeProject(projectId, await _projectIdToken());

  Future<List<ProjectRequirement>> _loadRequirements(String projectId) async =>
      _requirementsApi.list(projectId, await _projectIdToken());

  Future<List<RequirementDraft>> _generateRequirementDrafts(
    String projectId,
  ) async =>
      _requirementsApi.generateDrafts(projectId, await _projectIdToken());

  Future<List<ProjectRequirement>> _saveRequirementDrafts(
    String projectId,
    List<RequirementDraft> requirements,
  ) async => _requirementsApi.createDrafts(
    projectId,
    requirements,
    await _projectIdToken(),
  );

  Future<ProjectRequirement> _createRequirement(
    String projectId,
    RequirementDraft requirement,
  ) async =>
      _requirementsApi.create(projectId, requirement, await _projectIdToken());

  Future<ProjectRequirement> _updateRequirement(
    String projectId,
    ProjectRequirement existing,
    RequirementDraft changes,
  ) async => _requirementsApi.update(
    projectId,
    existing,
    changes,
    await _projectIdToken(),
  );

  Future<void> _deleteRequirement(
    String projectId,
    String requirementId,
  ) async => _requirementsApi.delete(
    projectId,
    requirementId,
    await _projectIdToken(),
  );

  Future<List<UserStory>> _loadUserStories(String projectId) async =>
      _userStoriesApi.list(projectId, await _projectIdToken());

  Future<UserStoryDraft> _generateUserStory(
    String projectId,
    UserStoryGenerateRequest input,
  ) async => _userStoriesApi.generate(projectId, input, await _projectIdToken());

  Future<UserStory> _createUserStory(
    String projectId,
    UserStoryDraft story,
  ) async => _userStoriesApi.create(projectId, story, await _projectIdToken());

  Future<UserStory> _updateUserStory(
    String projectId,
    String storyId,
    UserStoryDraft changes,
  ) async => _userStoriesApi.update(
    projectId,
    storyId,
    changes,
    await _projectIdToken(),
  );

  Future<void> _deleteUserStory(String projectId, String storyId) async =>
      _userStoriesApi.delete(projectId, storyId, await _projectIdToken());

  Future<List<ProjectTask>> _loadTasks(String projectId) async =>
      _tasksApi.list(projectId, await _projectIdToken());

  Future<ProjectTask> _createTask(String projectId, TaskDraft task) async =>
      _tasksApi.create(projectId, task, await _projectIdToken());

  Future<ProjectTask> _updateTask(
    String projectId,
    String taskId,
    TaskDraft changes,
  ) async => _tasksApi.update(projectId, taskId, changes, await _projectIdToken());

  Future<ProjectTask> _updateTaskStatus(
    String projectId,
    String taskId,
    String status,
  ) async =>
      _tasksApi.updateStatus(projectId, taskId, status, await _projectIdToken());

  Future<void> _deleteTask(String projectId, String taskId) async =>
      _tasksApi.delete(projectId, taskId, await _projectIdToken());

  Future<List<ProjectRisk>> _loadRisks(String projectId) async =>
      _risksApi.list(projectId, await _projectIdToken());

  Future<RiskAnalysisResult> _analyzeRisks(String projectId) async =>
      _risksApi.analyze(projectId, await _projectIdToken());

  Future<List<ProjectRisk>> _createRisksBulk(
    String projectId,
    List<RiskDraft> risks,
  ) async => _risksApi.createBulk(projectId, risks, await _projectIdToken());

  Future<ProjectRisk> _createRisk(String projectId, RiskDraft risk) async =>
      _risksApi.create(projectId, risk, await _projectIdToken());

  Future<ProjectRisk> _updateRisk(
    String projectId,
    String riskId,
    RiskDraft changes,
  ) async => _risksApi.update(projectId, riskId, changes, await _projectIdToken());

  Future<void> _deleteRisk(String projectId, String riskId) async =>
      _risksApi.delete(projectId, riskId, await _projectIdToken());

  Future<List<ProjectSprint>> _loadSprints(String projectId) async =>
      _sprintsApi.list(projectId, await _projectIdToken());

  Future<ProjectSprint> _createSprint(
    String projectId,
    SprintDraft sprint,
  ) async => _sprintsApi.create(projectId, sprint, await _projectIdToken());

  Future<ProjectSprint> _updateSprint(
    String projectId,
    String sprintId,
    SprintDraft changes,
  ) async => _sprintsApi.update(
    projectId,
    sprintId,
    changes,
    await _projectIdToken(),
  );

  Future<ProjectSprint> _updateSprintStatus(
    String projectId,
    String sprintId,
    String status,
  ) async => _sprintsApi.updateStatus(
    projectId,
    sprintId,
    status,
    await _projectIdToken(),
  );

  Future<void> _deleteSprint(String projectId, String sprintId) async =>
      _sprintsApi.delete(projectId, sprintId, await _projectIdToken());

  Future<ProjectAnalytics> _loadProjectAnalytics(String projectId) async =>
      _analyticsApi.getProjectAnalytics(projectId, await _projectIdToken());

  Future<AssistantChatResponse> _sendAssistantMessage(
    AssistantChatRequest request,
  ) async => _assistantApi.sendMessage(request, await _projectIdToken());

  Future<UserSettings> _loadSettings() async =>
      _settingsApi.getSettings(await _projectIdToken());

  Future<UserSettings> _saveSettings(UserSettings settings) async =>
      _settingsApi.updateSettings(settings, await _projectIdToken());

  Future<List<AppNotification>> _loadNotifications() async =>
      _settingsApi.listNotifications(await _projectIdToken());

  Future<void> _markNotificationRead(String notificationId) async =>
      _settingsApi.markNotificationRead(
        notificationId,
        await _projectIdToken(),
      );

  Future<void> _markAllNotificationsRead() async =>
      _settingsApi.markAllNotificationsRead(await _projectIdToken());

  Future<TeamWorkspace> _loadTeam() async =>
      _teamApi.getTeam(await _projectIdToken());

  Future<void> _setActiveTeamWorkspace(String workspaceId) async {
    await _teamApi.setActiveWorkspace(workspaceId, await _projectIdToken());
  }

  Future<String> _createTeamInvitation(String email) async {
    final currentUri = Uri.base;
    if ((currentUri.scheme != 'https' && currentUri.scheme != 'http') ||
        currentUri.host.isEmpty) {
      throw const TeamApiException(
        'Create invitation links from the ProjectFlow web app.',
      );
    }
    final invitation = await _teamApi.createInvitation(
      email,
      await _projectIdToken(),
    );
    final parameters = Map<String, String>.from(currentUri.queryParameters)
      ..['workspace_invitation'] = invitation.id
      ..['workspace_token'] = invitation.token;
    return currentUri.replace(queryParameters: parameters).toString();
  }

  Future<void> _cancelTeamInvitation(String invitationId) async {
    await _teamApi.cancelInvitation(invitationId, await _projectIdToken());
  }

  Future<void> _removeTeamMember(String memberId) async {
    await _teamApi.removeMember(memberId, await _projectIdToken());
  }

  Future<void> _loadDashboardOverview() async {
    if (!_hasVerifiedUser) return;
    setState(() {
      _dashboardLoading = true;
      _dashboardError = null;
    });
    try {
      final overview = await _dashboardApi.getOverview(await _projectIdToken());
      if (mounted) setState(() => _dashboardOverview = overview);
    } on DashboardApiException catch (error) {
      if (error.requiresSignIn) {
        _promptSignIn();
      } else if (mounted) {
        setState(() => _dashboardError = error.message);
      }
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        _promptSignIn();
      } else if (mounted) {
        setState(() => _dashboardError = error.message);
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _dashboardError = error.message);
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _dashboardError = 'Could not load your dashboard: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _dashboardLoading = false);
    }
  }

  Future<void> _enterWorkspace() async {
    if (_pendingInvitationId != null &&
        _pendingInvitationToken != null &&
        _hasVerifiedUser) {
      try {
        await _teamApi.acceptInvitation(
          invitationId: _pendingInvitationId!,
          token: _pendingInvitationToken!,
          idToken: await _projectIdToken(),
        );
      } on ProjectStoreApiException catch (error) {
        throw AuthProfileApiException(error.message);
      } on TeamApiException catch (error) {
        throw AuthProfileApiException(error.message);
      }
    }
    if (mounted) setState(() => _isAuthenticated = true);
    if (_hasVerifiedUser) await _loadDashboardOverview();
  }

  void _enterDemo() {
    setState(() => _isAuthenticated = true);
  }

  void _openProject(ProjectPlan plan) {
    setState(() {
      _generatedPlan = plan;
      _screen = 'AI-Generated Project Plan';
    });
  }

  void _promptSignIn() {
    setState(() => _isAuthenticated = false);
  }

  @override
  void dispose() {
    _authProfileApi.close();
    _dashboardApi.close();
    _projectStoreApi.close();
    _requirementsApi.close();
    _teamApi.close();
    _userStoriesApi.close();
    _tasksApi.close();
    _risksApi.close();
    _sprintsApi.close();
    _analyticsApi.close();
    _assistantApi.close();
    _settingsApi.close();
    super.dispose();
  }

  void _selectNavigation(String destination) {
    setState(() => _screen = _screenForNavigation(destination));
    if (destination == 'Overview') _loadDashboardOverview();
  }

  void _navigateToScreen(String destination) {
    setState(() => _screen = destination);
    if (destination == 'Overview') _loadDashboardOverview();
  }

  Future<void> _generatePlan(
    ProjectBrief brief,
    PlannerProgressCallback onProgress,
  ) async {
    final plan = _hasVerifiedUser
        ? await _projectStoreApi.generatePlan(
            brief,
            await _projectIdToken(),
            onProgress: onProgress,
          )
        : await _planGenerator.generate(brief);
    if (!mounted) return;
    setState(() {
      _generatedPlan = plan;
      _screen = 'AI-Generated Project Plan';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return ProjectFlowAuth(
        onEnter: _enterWorkspace,
        onEnterDemo: _enterDemo,
        onSaveOnboarding: _saveOnboarding,
        onCheckOnboarding: _hasCompletedOnboarding,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 800;
        return Scaffold(
          backgroundColor: _background,
          drawer: isDesktop
              ? null
              : Drawer(
                  width: 270,
                  backgroundColor: _sidebarBackground,
                  child: SafeArea(
                    child: Builder(
                      builder: (drawerContext) => _Sidebar(
                        collapsed: false,
                        showToggle: false,
                        selectedNavigation: _navigationForScreen(_screen),
                        onToggleCollapsed: () {},
                        onDestinationSelected: (destination) {
                          Scaffold.of(drawerContext).closeDrawer();
                          _selectNavigation(destination);
                        },
                      ),
                    ),
                  ),
                ),
          body: isDesktop
              ? Row(
                  children: [
                    SizedBox(
                      width: _sidebarCollapsed ? 76 : 244,
                      child: _Sidebar(
                        collapsed: _sidebarCollapsed,
                        showToggle: true,
                        selectedNavigation: _navigationForScreen(_screen),
                        onToggleCollapsed: () {
                          setState(
                            () => _sidebarCollapsed = !_sidebarCollapsed,
                          );
                        },
                        onDestinationSelected: _selectNavigation,
                      ),
                    ),
                    Expanded(
                      child: _MainArea(
                        isMobile: false,
                        screen: _screen,
                        generatedPlan: _generatedPlan,
                        onDestinationSelected: _navigateToScreen,
                        onGeneratePlan: _generatePlan,
                        hasVerifiedUser: _hasVerifiedUser,
                        dashboardOverview: _dashboardOverview,
                        dashboardLoading: _dashboardLoading,
                        dashboardError: _dashboardError,
                        onReloadDashboard: _loadDashboardOverview,
                        onLoadProjects: _loadProjects,
                        onOpenProject: _openProject,
                        onSetProjectArchived: _setProjectArchived,
                        onDeleteProject: _deleteProject,
                        onResumeProject: _resumeProject,
                        onSignInRequired: _promptSignIn,
                        onLoadRequirements: _loadRequirements,
                        onGenerateRequirementDrafts: _generateRequirementDrafts,
                        onSaveRequirementDrafts: _saveRequirementDrafts,
                        onCreateRequirement: _createRequirement,
                        onUpdateRequirement: _updateRequirement,
                        onDeleteRequirement: _deleteRequirement,
                        onLoadUserStories: _loadUserStories,
                        onGenerateUserStory: _generateUserStory,
                        onCreateUserStory: _createUserStory,
                        onUpdateUserStory: _updateUserStory,
                        onDeleteUserStory: _deleteUserStory,
                        onLoadTasks: _loadTasks,
                        onCreateTask: _createTask,
                        onUpdateTask: _updateTask,
                        onUpdateTaskStatus: _updateTaskStatus,
                        onDeleteTask: _deleteTask,
                        onLoadRisks: _loadRisks,
                        onAnalyzeRisks: _analyzeRisks,
                        onCreateRisksBulk: _createRisksBulk,
                        onCreateRisk: _createRisk,
                        onUpdateRisk: _updateRisk,
                        onDeleteRisk: _deleteRisk,
                        onLoadSprints: _loadSprints,
                        onCreateSprint: _createSprint,
                        onUpdateSprint: _updateSprint,
                        onUpdateSprintStatus: _updateSprintStatus,
                        onDeleteSprint: _deleteSprint,
                        onLoadProjectAnalytics: _loadProjectAnalytics,
                        onSendAssistantMessage: _sendAssistantMessage,
                        onLoadSettings: _loadSettings,
                        onSaveSettings: _saveSettings,
                        onLoadNotifications: _loadNotifications,
                        onMarkNotificationRead: _markNotificationRead,
                        onMarkAllNotificationsRead: _markAllNotificationsRead,
                        onLoadTeam: _loadTeam,
                        onSetActiveTeamWorkspace: _setActiveTeamWorkspace,
                        onCreateTeamInvitation: _createTeamInvitation,
                        onCancelTeamInvitation: _cancelTeamInvitation,
                        onRemoveTeamMember: _removeTeamMember,
                      ),
                    ),
                  ],
                )
              : _MainArea(
                  isMobile: true,
                  screen: _screen,
                  generatedPlan: _generatedPlan,
                  onDestinationSelected: _navigateToScreen,
                  onGeneratePlan: _generatePlan,
                  hasVerifiedUser: _hasVerifiedUser,
                  dashboardOverview: _dashboardOverview,
                  dashboardLoading: _dashboardLoading,
                  dashboardError: _dashboardError,
                  onReloadDashboard: _loadDashboardOverview,
                  onLoadProjects: _loadProjects,
                  onOpenProject: _openProject,
                  onSetProjectArchived: _setProjectArchived,
                  onDeleteProject: _deleteProject,
                  onResumeProject: _resumeProject,
                  onSignInRequired: _promptSignIn,
                  onLoadRequirements: _loadRequirements,
                  onGenerateRequirementDrafts: _generateRequirementDrafts,
                  onSaveRequirementDrafts: _saveRequirementDrafts,
                  onCreateRequirement: _createRequirement,
                  onUpdateRequirement: _updateRequirement,
                  onDeleteRequirement: _deleteRequirement,
                  onLoadUserStories: _loadUserStories,
                  onGenerateUserStory: _generateUserStory,
                  onCreateUserStory: _createUserStory,
                  onUpdateUserStory: _updateUserStory,
                  onDeleteUserStory: _deleteUserStory,
                  onLoadTasks: _loadTasks,
                  onCreateTask: _createTask,
                  onUpdateTask: _updateTask,
                  onUpdateTaskStatus: _updateTaskStatus,
                  onDeleteTask: _deleteTask,
                  onLoadRisks: _loadRisks,
                  onAnalyzeRisks: _analyzeRisks,
                  onCreateRisksBulk: _createRisksBulk,
                  onCreateRisk: _createRisk,
                  onUpdateRisk: _updateRisk,
                  onDeleteRisk: _deleteRisk,
                  onLoadSprints: _loadSprints,
                  onCreateSprint: _createSprint,
                  onUpdateSprint: _updateSprint,
                  onUpdateSprintStatus: _updateSprintStatus,
                  onDeleteSprint: _deleteSprint,
                  onLoadProjectAnalytics: _loadProjectAnalytics,
                  onSendAssistantMessage: _sendAssistantMessage,
                  onLoadSettings: _loadSettings,
                  onSaveSettings: _saveSettings,
                  onLoadNotifications: _loadNotifications,
                  onMarkNotificationRead: _markNotificationRead,
                  onMarkAllNotificationsRead: _markAllNotificationsRead,
                  onLoadTeam: _loadTeam,
                  onSetActiveTeamWorkspace: _setActiveTeamWorkspace,
                  onCreateTeamInvitation: _createTeamInvitation,
                  onCancelTeamInvitation: _cancelTeamInvitation,
                  onRemoveTeamMember: _removeTeamMember,
                ),
        );
      },
    );
  }
}

class _MainArea extends StatelessWidget {
  const _MainArea({
    required this.isMobile,
    required this.screen,
    required this.generatedPlan,
    required this.onDestinationSelected,
    required this.onGeneratePlan,
    required this.hasVerifiedUser,
    required this.dashboardOverview,
    required this.dashboardLoading,
    required this.dashboardError,
    required this.onReloadDashboard,
    required this.onSignInRequired,
    required this.onLoadProjects,
    required this.onOpenProject,
    required this.onSetProjectArchived,
    required this.onDeleteProject,
    required this.onResumeProject,
    required this.onLoadRequirements,
    required this.onGenerateRequirementDrafts,
    required this.onSaveRequirementDrafts,
    required this.onCreateRequirement,
    required this.onUpdateRequirement,
    required this.onDeleteRequirement,
    required this.onLoadUserStories,
    required this.onGenerateUserStory,
    required this.onCreateUserStory,
    required this.onUpdateUserStory,
    required this.onDeleteUserStory,
    required this.onLoadTasks,
    required this.onCreateTask,
    required this.onUpdateTask,
    required this.onUpdateTaskStatus,
    required this.onDeleteTask,
    required this.onLoadRisks,
    required this.onAnalyzeRisks,
    required this.onCreateRisksBulk,
    required this.onCreateRisk,
    required this.onUpdateRisk,
    required this.onDeleteRisk,
    required this.onLoadSprints,
    required this.onCreateSprint,
    required this.onUpdateSprint,
    required this.onUpdateSprintStatus,
    required this.onDeleteSprint,
    required this.onLoadProjectAnalytics,
    required this.onSendAssistantMessage,
    required this.onLoadSettings,
    required this.onSaveSettings,
    required this.onLoadNotifications,
    required this.onMarkNotificationRead,
    required this.onMarkAllNotificationsRead,
    required this.onLoadTeam,
    required this.onSetActiveTeamWorkspace,
    required this.onCreateTeamInvitation,
    required this.onCancelTeamInvitation,
    required this.onRemoveTeamMember,
  });

  final bool isMobile;
  final String screen;
  final ProjectPlan? generatedPlan;
  final ValueChanged<String> onDestinationSelected;
  final Future<void> Function(ProjectBrief, PlannerProgressCallback)
  onGeneratePlan;
  final bool hasVerifiedUser;
  final DashboardOverview? dashboardOverview;
  final bool dashboardLoading;
  final String? dashboardError;
  final Future<void> Function() onReloadDashboard;
  final VoidCallback onSignInRequired;
  final Future<List<ProjectPlan>> Function() onLoadProjects;
  final ValueChanged<ProjectPlan> onOpenProject;
  final Future<void> Function(String, bool) onSetProjectArchived;
  final Future<void> Function(String) onDeleteProject;
  final Future<ProjectPlan> Function(String) onResumeProject;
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
  final Future<List<UserStory>> Function(String) onLoadUserStories;
  final Future<UserStoryDraft> Function(String, UserStoryGenerateRequest)
  onGenerateUserStory;
  final Future<UserStory> Function(String, UserStoryDraft) onCreateUserStory;
  final Future<UserStory> Function(String, String, UserStoryDraft)
  onUpdateUserStory;
  final Future<void> Function(String, String) onDeleteUserStory;
  final Future<List<ProjectTask>> Function(String) onLoadTasks;
  final Future<ProjectTask> Function(String, TaskDraft) onCreateTask;
  final Future<ProjectTask> Function(String, String, TaskDraft) onUpdateTask;
  final Future<ProjectTask> Function(String, String, String) onUpdateTaskStatus;
  final Future<void> Function(String, String) onDeleteTask;
  final Future<List<ProjectRisk>> Function(String) onLoadRisks;
  final Future<RiskAnalysisResult> Function(String) onAnalyzeRisks;
  final Future<List<ProjectRisk>> Function(String, List<RiskDraft>)
  onCreateRisksBulk;
  final Future<ProjectRisk> Function(String, RiskDraft) onCreateRisk;
  final Future<ProjectRisk> Function(String, String, RiskDraft) onUpdateRisk;
  final Future<void> Function(String, String) onDeleteRisk;
  final Future<List<ProjectSprint>> Function(String) onLoadSprints;
  final Future<ProjectSprint> Function(String, SprintDraft) onCreateSprint;
  final Future<ProjectSprint> Function(String, String, SprintDraft)
  onUpdateSprint;
  final Future<ProjectSprint> Function(String, String, String)
  onUpdateSprintStatus;
  final Future<void> Function(String, String) onDeleteSprint;
  final Future<ProjectAnalytics> Function(String) onLoadProjectAnalytics;
  final Future<AssistantChatResponse> Function(AssistantChatRequest)
  onSendAssistantMessage;
  final Future<UserSettings> Function() onLoadSettings;
  final Future<UserSettings> Function(UserSettings) onSaveSettings;
  final Future<List<AppNotification>> Function() onLoadNotifications;
  final Future<void> Function(String) onMarkNotificationRead;
  final Future<void> Function() onMarkAllNotificationsRead;
  final Future<TeamWorkspace> Function() onLoadTeam;
  final Future<void> Function(String) onSetActiveTeamWorkspace;
  final Future<String> Function(String) onCreateTeamInvitation;
  final Future<void> Function(String) onCancelTeamInvitation;
  final Future<void> Function(String) onRemoveTeamMember;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(
          isMobile: isMobile,
          onAskAi: () => onDestinationSelected('AI Project Assistant'),
          onNotifications: () => onDestinationSelected('Notifications'),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 30,
              isMobile ? 20 : 28,
              isMobile ? 14 : 30,
              isMobile ? 24 : 52,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1600),
                child: screen == 'Overview'
                    ? _Dashboard(
                        isMobile: isMobile,
                        onDestinationSelected: onDestinationSelected,
                        signedIn: hasVerifiedUser,
                        overview: dashboardOverview,
                        isLoading: dashboardLoading,
                        errorMessage: dashboardError,
                        onRetry: onReloadDashboard,
                        onSignInRequired: onSignInRequired,
                      )
                    : ProjectFlowScreens.build(
                        screen,
                        isMobile: isMobile,
                        onNavigate: onDestinationSelected,
                        generatedPlan: generatedPlan,
                        onGeneratePlan: onGeneratePlan,
                        hasVerifiedUser: hasVerifiedUser,
                        onLoadProjects: onLoadProjects,
                        onOpenProject: onOpenProject,
                        onSetProjectArchived: onSetProjectArchived,
                        onDeleteProject: onDeleteProject,
                        onResumeProject: onResumeProject,
                        onSignInRequired: onSignInRequired,
                        onLoadRequirements: onLoadRequirements,
                        onGenerateRequirementDrafts:
                            onGenerateRequirementDrafts,
                        onSaveRequirementDrafts: onSaveRequirementDrafts,
                        onCreateRequirement: onCreateRequirement,
                        onUpdateRequirement: onUpdateRequirement,
                        onDeleteRequirement: onDeleteRequirement,
                        onLoadUserStories: onLoadUserStories,
                        onGenerateUserStory: onGenerateUserStory,
                        onCreateUserStory: onCreateUserStory,
                        onUpdateUserStory: onUpdateUserStory,
                        onDeleteUserStory: onDeleteUserStory,
                        onLoadTasks: onLoadTasks,
                        onCreateTask: onCreateTask,
                        onUpdateTask: onUpdateTask,
                        onUpdateTaskStatus: onUpdateTaskStatus,
                        onDeleteTask: onDeleteTask,
                        onLoadRisks: onLoadRisks,
                        onAnalyzeRisks: onAnalyzeRisks,
                        onCreateRisksBulk: onCreateRisksBulk,
                        onCreateRisk: onCreateRisk,
                        onUpdateRisk: onUpdateRisk,
                        onDeleteRisk: onDeleteRisk,
                        onLoadSprints: onLoadSprints,
                        onCreateSprint: onCreateSprint,
                        onUpdateSprint: onUpdateSprint,
                        onUpdateSprintStatus: onUpdateSprintStatus,
                        onDeleteSprint: onDeleteSprint,
                        onLoadProjectAnalytics: onLoadProjectAnalytics,
                        onSendAssistantMessage: onSendAssistantMessage,
                        onLoadSettings: onLoadSettings,
                        onSaveSettings: onSaveSettings,
                        onLoadNotifications: onLoadNotifications,
                        onMarkNotificationRead: onMarkNotificationRead,
                        onMarkAllNotificationsRead: onMarkAllNotificationsRead,
                        onLoadTeam: onLoadTeam,
                        onSetActiveTeamWorkspace: onSetActiveTeamWorkspace,
                        onCreateTeamInvitation: onCreateTeamInvitation,
                        onCancelTeamInvitation: onCancelTeamInvitation,
                        onRemoveTeamMember: onRemoveTeamMember,
                      ),
              ),
            ),
          ),
        ),
        if (isMobile)
          _MobileNavigation(
            screen: screen,
            onDestinationSelected: onDestinationSelected,
          ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.collapsed,
    required this.showToggle,
    required this.selectedNavigation,
    required this.onToggleCollapsed,
    required this.onDestinationSelected,
  });

  final bool collapsed;
  final bool showToggle;
  final String selectedNavigation;
  final VoidCallback onToggleCollapsed;
  final ValueChanged<String> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _sidebarBackground,
      padding: EdgeInsets.fromLTRB(collapsed ? 12 : 14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 42,
            child: Row(
              children: [
                Expanded(child: _ProjectFlowLogo(compact: collapsed)),
                if (showToggle)
                  IconButton(
                    tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                    onPressed: onToggleCollapsed,
                    icon: Icon(
                      collapsed
                          ? Icons.keyboard_double_arrow_right
                          : Icons.keyboard_double_arrow_left,
                      size: 18,
                    ),
                    color: _muted,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.025),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _cardBorder),
            ),
            padding: EdgeInsets.all(collapsed ? 8 : 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_purple, _indigo]),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text(
                    'PF',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
                if (!collapsed) ...[
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PixelForge Labs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Product workspace',
                          style: TextStyle(
                            fontSize: 8,
                            height: 1,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 16,
                    color: _muted,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final item in _navigationItems)
                  _SidebarItem(
                    item: item,
                    selected: item.title == selectedNavigation,
                    collapsed: collapsed,
                    onTap: () => onDestinationSelected(item.title),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _cardBorder)),
            ),
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onDestinationSelected('Settings'),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _purple.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            size: 16,
                            color: Color(0xFFC4B5FD),
                          ),
                        ),
                        if (!collapsed) ...[
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Upgrade your plan',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Unlock advanced AI',
                                  style: TextStyle(fontSize: 9, color: _muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const _Avatar(name: 'Alex Morgan'),
                    if (!collapsed) ...[
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Alex Morgan',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'alex@pixelforge.io',
                              style: TextStyle(fontSize: 9, color: _muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.more_horiz, size: 17, color: _muted),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final _NavigationItem item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? const Color(0xFFC4B5FD)
        : const Color(0xFF8E9AB0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Tooltip(
        message: collapsed ? item.title : '',
        child: Material(
          color: selected
              ? _purple.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: onTap,
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  if (selected)
                    Container(
                      width: 3,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(3),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: collapsed ? 0 : 12,
                      ),
                      child: Row(
                        mainAxisAlignment: collapsed
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        children: [
                          Icon(item.icon, size: 18, color: foreground),
                          if (!collapsed) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (item.title == 'Risk Analysis')
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _red.withValues(alpha: 0.17),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  '3',
                                  style: TextStyle(
                                    color: Color(0xFFF87171),
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.isMobile,
    required this.onAskAi,
    required this.onNotifications,
  });

  final bool isMobile;
  final VoidCallback onAskAi;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: isMobile ? 60 : 70,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 28),
      decoration: BoxDecoration(
        color: _background.withValues(alpha: 0.92),
        border: const Border(bottom: BorderSide(color: _cardBorder)),
      ),
      child: Row(
        children: [
          if (isMobile)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open navigation',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
                color: _muted,
              ),
            ),
          if (!isMobile)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: const _GlobalSearch(),
                ),
              ),
            )
          else
            const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AskAiButton(onPressed: onAskAi, compact: isMobile),
              const SizedBox(width: 8),
              _NotificationButton(onPressed: onNotifications),
              if (!isMobile) ...[
                const SizedBox(width: 10),
                Container(
                  height: 38,
                  padding: const EdgeInsets.only(left: 9),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: _cardBorder)),
                  ),
                  child: const Row(
                    children: [
                      _Avatar(name: 'Alex Morgan'),
                      SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alex Morgan',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Project Manager',
                            style: TextStyle(fontSize: 8, color: _muted),
                          ),
                        ],
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.keyboard_arrow_down, size: 16, color: _muted),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GlobalSearch extends StatelessWidget {
  const _GlobalSearch();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Row(
        children: [
          Icon(Icons.search, color: _muted, size: 18),
          SizedBox(width: 9),
          Expanded(
            child: TextField(
              style: TextStyle(color: _foreground, fontSize: 11),
              decoration: InputDecoration(
                hintText: 'Search projects, tasks, people...',
                hintStyle: TextStyle(color: _muted, fontSize: 11),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          SizedBox(width: 8),
          Text('⌘ K', style: TextStyle(color: Color(0xFF64748B), fontSize: 9)),
        ],
      ),
    );
  }
}

class _AskAiButton extends StatelessWidget {
  const _AskAiButton({required this.onPressed, required this.compact});

  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFD8D4FF),
        backgroundColor: _purple.withValues(alpha: 0.07),
        side: BorderSide(color: _purple.withValues(alpha: 0.2)),
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_purple, _indigo]),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 14,
              color: Colors.white,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 7),
            const Text(
              'Ask ProjectFlow',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_none_rounded, size: 20),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: _pink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
      color: _muted,
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.isMobile,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String action;
  final bool isMobile;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PROJECTFLOW / OVERVIEW',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 8,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: _foreground,
                  fontSize: isMobile ? 20 : 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _PrimaryButton(
          label: action,
          icon: Icons.add,
          compact: isMobile,
          onPressed: onAction,
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.isMobile, required this.overview});

  final bool isMobile;
  final DashboardOverview overview;

  @override
  Widget build(BuildContext context) {
    final stats = <_StatData>[
      _StatData(
        label: 'Total projects',
        value: '${overview.totalProjects}',
        delta: 'all workspaces',
        icon: Icons.folder_open_outlined,
        color: _purple,
      ),
      _StatData(
        label: 'Active projects',
        value: '${overview.activeProjects}',
        delta: 'in progress',
        icon: Icons.sync_rounded,
        color: _cyan,
      ),
      _StatData(
        label: 'Completed projects',
        value: '${overview.completedProjects}',
        delta: 'complete',
        icon: Icons.check_rounded,
        color: _green,
      ),
      _StatData(
        label: 'Archived projects',
        value: '${overview.archivedProjects}',
        delta: 'archived',
        icon: Icons.archive_outlined,
        color: _amber,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 600
            ? 2
            : constraints.maxWidth < 1050
            ? 2
            : 4;
        const spacing = 14.0;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: _StatCard(data: stat, compact: isMobile),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data, required this.compact});

  final _StatData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: EdgeInsets.all(compact ? 11 : 16),
      child: Row(
        children: [
          Container(
            width: compact ? 31 : 38,
            height: compact ? 31 : 38,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.color, size: 19),
          ),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      data.value,
                      style: TextStyle(
                        color: _foreground,
                        fontSize: compact ? 17 : 21,
                        height: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 7),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            data.delta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: data.delta.startsWith('+')
                                  ? const Color(0xFF34D399)
                                  : _muted,
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((part) => part.characters.first).join();
  }

  @override
  Widget build(BuildContext context) {
    const size = 31.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_purple, Color.lerp(_purple, _indigo, 0.6)!],
        ),
        shape: BoxShape.circle,
        border: Border.all(color: _card, width: 2),
      ),
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: size < 28 ? 7 : 8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProjectFlowLogo extends StatelessWidget {
  const _ProjectFlowLogo({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 29,
          height: 29,
          child: Stack(
            children: [
              _LogoDiamond(left: 8, top: 1, color: const Color(0xFFA78BFA)),
              _LogoDiamond(left: 2, top: 12, color: _indigo),
              _LogoDiamond(left: 14, top: 12, color: _cyan),
            ],
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 9),
          const Flexible(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                children: [
                  TextSpan(text: 'ProjectFlow'),
                  TextSpan(
                    text: ' AI',
                    style: TextStyle(color: Color(0xFFA78BFA)),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

class _LogoDiamond extends StatelessWidget {
  const _LogoDiamond({
    required this.left,
    required this.top,
    required this.color,
  });

  final double left;
  final double top;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      child: Transform.rotate(
        angle: 0.785,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.compact,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_purple, _indigo]),
        borderRadius: BorderRadius.circular(9),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.2),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 15),
          minimumSize: const Size(0, 38),
          textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: _foreground,
        backgroundColor: Colors.white.withValues(alpha: 0.035),
        side: const BorderSide(color: _cardBorder),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _card,
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({
    required this.screen,
    required this.onDestinationSelected,
  });

  final String screen;
  final ValueChanged<String> onDestinationSelected;

  static const items = <_NavigationItem>[
    _NavigationItem('Overview', Icons.grid_view_rounded),
    _NavigationItem('My Projects', Icons.folder_open_outlined),
    _NavigationItem('Tasks', Icons.check_circle_outline_rounded),
    _NavigationItem('AI Project Assistant', Icons.auto_awesome_outlined),
    _NavigationItem('Settings', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: _sidebarBackground.withValues(alpha: 0.97),
        border: const Border(top: BorderSide(color: _cardBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final item in items)
            Expanded(
              child: InkWell(
                onTap: () => onDestinationSelected(item.title),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 18,
                      color: item.title == _navigationForScreen(screen)
                          ? const Color(0xFFA78BFA)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title == 'AI Project Assistant'
                          ? 'AI'
                          : item.title.replaceFirst('My ', ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 7,
                        color: item.title == _navigationForScreen(screen)
                            ? const Color(0xFFA78BFA)
                            : const Color(0xFF64748B),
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

class _NavigationItem {
  const _NavigationItem(this.title, this.icon);

  final String title;
  final IconData icon;
}

class _StatData {
  const _StatData({
    required this.label,
    required this.value,
    required this.delta,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String delta;
  final IconData icon;
  final Color color;
}
