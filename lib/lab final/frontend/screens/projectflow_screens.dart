import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test_app/projectflow_ai/application/analytics_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/assistant_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_store_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/risks_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/settings_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/sprints_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/tasks_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/team_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/user_stories_api.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_plan.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_requirement.dart';

part 'projectflow/projects_screen.dart';
part 'projectflow/planner_screen.dart';
part 'projectflow/generated_plan_screen.dart';
part 'projectflow/requirements_screen.dart';
part 'projectflow/user_stories_screen.dart';
part 'projectflow/task_board_screen.dart';
part 'projectflow/risk_screen.dart';
part 'projectflow/sprint_screen.dart';
part 'projectflow/sprint_planning_screen.dart';
part 'projectflow/analytics_screen.dart';
part 'projectflow/team_screen.dart';
part 'projectflow/assistant_screen.dart';
part 'projectflow/detail_screen.dart';
part 'projectflow/shared_widgets.dart';

const _surface = Color(0xFF111426);
const _card = Color(0xFF171B30);
const _border = Color(0x2223344D);
const _text = Color(0xFFF8FAFC);
const _muted = Color(0xFF94A3B8);
const _purple = Color(0xFF8B5CF6);
const _indigo = Color(0xFF6366F1);
const _cyan = Color(0xFF22D3EE);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

class ProjectFlowScreens {
  const ProjectFlowScreens._();

  static Widget build(
    String screen, {
    required bool isMobile,
    required ValueChanged<String> onNavigate,
    required ProjectPlan? generatedPlan,
    required Future<void> Function(ProjectBrief, PlannerProgressCallback)
    onGeneratePlan,
    required bool hasVerifiedUser,
    required Future<List<ProjectPlan>> Function() onLoadProjects,
    required ValueChanged<ProjectPlan> onOpenProject,
    required Future<void> Function(String, bool) onSetProjectArchived,
    required Future<void> Function(String) onDeleteProject,
    required Future<ProjectPlan> Function(String) onResumeProject,
    required VoidCallback onSignInRequired,
    required Future<List<ProjectRequirement>> Function(String)
    onLoadRequirements,
    required Future<List<RequirementDraft>> Function(String)
    onGenerateRequirementDrafts,
    required Future<List<ProjectRequirement>> Function(
      String,
      List<RequirementDraft>,
    )
    onSaveRequirementDrafts,
    required Future<ProjectRequirement> Function(String, RequirementDraft)
    onCreateRequirement,
    required Future<ProjectRequirement> Function(
      String,
      ProjectRequirement,
      RequirementDraft,
    )
    onUpdateRequirement,
    required Future<void> Function(String, String) onDeleteRequirement,
    Future<List<UserStory>> Function(String)? onLoadUserStories,
    Future<UserStoryDraft> Function(String, UserStoryGenerateRequest)?
    onGenerateUserStory,
    Future<UserStory> Function(String, UserStoryDraft)? onCreateUserStory,
    Future<UserStory> Function(String, String, UserStoryDraft)?
    onUpdateUserStory,
    Future<void> Function(String, String)? onDeleteUserStory,
    Future<List<ProjectTask>> Function(String)? onLoadTasks,
    Future<ProjectTask> Function(String, TaskDraft)? onCreateTask,
    Future<ProjectTask> Function(String, String, TaskDraft)? onUpdateTask,
    Future<ProjectTask> Function(String, String, String)? onUpdateTaskStatus,
    Future<void> Function(String, String)? onDeleteTask,
    Future<List<ProjectRisk>> Function(String)? onLoadRisks,
    Future<RiskAnalysisResult> Function(String)? onAnalyzeRisks,
    Future<List<ProjectRisk>> Function(String, List<RiskDraft>)?
    onCreateRisksBulk,
    Future<ProjectRisk> Function(String, RiskDraft)? onCreateRisk,
    Future<ProjectRisk> Function(String, String, RiskDraft)? onUpdateRisk,
    Future<void> Function(String, String)? onDeleteRisk,
    Future<List<ProjectSprint>> Function(String)? onLoadSprints,
    Future<ProjectSprint> Function(String, SprintDraft)? onCreateSprint,
    Future<ProjectSprint> Function(String, String, SprintDraft)? onUpdateSprint,
    Future<ProjectSprint> Function(String, String, String)?
    onUpdateSprintStatus,
    Future<void> Function(String, String)? onDeleteSprint,
    Future<ProjectAnalytics> Function(String)? onLoadProjectAnalytics,
    Future<AssistantChatResponse> Function(AssistantChatRequest)?
    onSendAssistantMessage,
    Future<UserSettings> Function()? onLoadSettings,
    Future<UserSettings> Function(UserSettings)? onSaveSettings,
    Future<List<AppNotification>> Function()? onLoadNotifications,
    Future<void> Function(String)? onMarkNotificationRead,
    Future<void> Function()? onMarkAllNotificationsRead,
    required Future<TeamWorkspace> Function() onLoadTeam,
    required Future<void> Function(String) onSetActiveTeamWorkspace,
    required Future<String> Function(String) onCreateTeamInvitation,
    required Future<void> Function(String) onCancelTeamInvitation,
    required Future<void> Function(String) onRemoveTeamMember,
  }) {
    return switch (screen) {
      'My Projects' => _ProjectsScreen(
        isMobile: isMobile,
        signedIn: hasVerifiedUser,
        onNavigate: onNavigate,
        onLoadProjects: onLoadProjects,
        onOpenProject: onOpenProject,
        onSetProjectArchived: onSetProjectArchived,
        onDeleteProject: onDeleteProject,
        onResumeProject: onResumeProject,
        onSignInRequired: onSignInRequired,
      ),
      'AI Project Planner' => _PlannerScreen(
        signedIn: hasVerifiedUser,
        onGeneratePlan: onGeneratePlan,
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'AI-Generated Project Plan' => _GeneratedPlanScreen(plan: generatedPlan),
      'Requirements Management' => _RequirementsScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadRequirements: onLoadRequirements,
        onGenerateRequirementDrafts: onGenerateRequirementDrafts,
        onSaveRequirementDrafts: onSaveRequirementDrafts,
        onCreateRequirement: onCreateRequirement,
        onUpdateRequirement: onUpdateRequirement,
        onDeleteRequirement: onDeleteRequirement,
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'User Stories Generator' => _UserStoriesScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadRequirements: onLoadRequirements,
        onLoadUserStories: onLoadUserStories ?? (_) async => const [],
        onGenerateUserStory:
            onGenerateUserStory ??
            (_, _) async => throw UnimplementedError('onGenerateUserStory'),
        onCreateUserStory:
            onCreateUserStory ??
            (_, _) async => throw UnimplementedError('onCreateUserStory'),
        onUpdateUserStory:
            onUpdateUserStory ??
            (_, _, _) async => throw UnimplementedError('onUpdateUserStory'),
        onDeleteUserStory: onDeleteUserStory ?? (_, _) async {},
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Task Management Dashboard' => _TaskBoardScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadTasks: onLoadTasks ?? (_) async => const [],
        onCreateTask:
            onCreateTask ??
            (_, _) async => throw UnimplementedError('onCreateTask'),
        onUpdateTask:
            onUpdateTask ??
            (_, _, _) async => throw UnimplementedError('onUpdateTask'),
        onUpdateTaskStatus:
            onUpdateTaskStatus ??
            (_, _, _) async => throw UnimplementedError('onUpdateTaskStatus'),
        onDeleteTask: onDeleteTask ?? (_, _) async {},
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Risk Analysis Dashboard' => _RiskScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadRisks: onLoadRisks ?? (_) async => const [],
        onAnalyzeRisks:
            onAnalyzeRisks ??
            (_) async => throw UnimplementedError('onAnalyzeRisks'),
        onCreateRisksBulk: onCreateRisksBulk ?? (_, _) async => const [],
        onCreateRisk:
            onCreateRisk ??
            (_, _) async => throw UnimplementedError('onCreateRisk'),
        onUpdateRisk:
            onUpdateRisk ??
            (_, _, _) async => throw UnimplementedError('onUpdateRisk'),
        onDeleteRisk: onDeleteRisk ?? (_, _) async {},
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'AI Risk Detection' => _RiskScreen(
        detection: true,
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadRisks: onLoadRisks ?? (_) async => const [],
        onAnalyzeRisks:
            onAnalyzeRisks ??
            (_) async => throw UnimplementedError('onAnalyzeRisks'),
        onCreateRisksBulk: onCreateRisksBulk ?? (_, _) async => const [],
        onCreateRisk:
            onCreateRisk ??
            (_, _) async => throw UnimplementedError('onCreateRisk'),
        onUpdateRisk:
            onUpdateRisk ??
            (_, _, _) async => throw UnimplementedError('onUpdateRisk'),
        onDeleteRisk: onDeleteRisk ?? (_, _) async {},
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Sprint Dashboard' => _SprintScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadSprints: onLoadSprints ?? (_) async => const [],
        onLoadTasks: onLoadTasks ?? (_) async => const [],
        onUpdateSprintStatus:
            onUpdateSprintStatus ??
            (_, _, _) async => throw UnimplementedError('onUpdateSprintStatus'),
        onDeleteSprint: onDeleteSprint ?? (_, _) async {},
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Sprint Planning' => _SprintPlanningScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadTasks: onLoadTasks ?? (_) async => const [],
        onCreateSprint:
            onCreateSprint ??
            (_, _) async => throw UnimplementedError('onCreateSprint'),
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Sprint Reports' => _AnalyticsScreen(
        sprint: true,
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadAnalytics:
            onLoadProjectAnalytics ??
            (_) async => throw UnimplementedError('onLoadProjectAnalytics'),
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Project Analytics' => _AnalyticsScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onLoadAnalytics:
            onLoadProjectAnalytics ??
            (_) async => throw UnimplementedError('onLoadProjectAnalytics'),
        onSignInRequired: onSignInRequired,
        onNavigate: onNavigate,
      ),
      'Team Management' => _TeamScreen(
        isMobile: isMobile,
        signedIn: hasVerifiedUser,
        onLoadTeam: onLoadTeam,
        onSetActiveWorkspace: onSetActiveTeamWorkspace,
        onCreateInvitation: onCreateTeamInvitation,
        onCancelInvitation: onCancelTeamInvitation,
        onRemoveMember: onRemoveTeamMember,
        onSignInRequired: onSignInRequired,
      ),
      'AI Project Assistant' => _AssistantScreen(
        signedIn: hasVerifiedUser,
        onLoadProjects: onLoadProjects,
        onSendMessage:
            onSendAssistantMessage ??
            (_) async => throw UnimplementedError('onSendAssistantMessage'),
        onSignInRequired: onSignInRequired,
      ),
      'Settings' => _SettingsScreen(
        signedIn: hasVerifiedUser,
        onLoadSettings:
            onLoadSettings ??
            () async => throw UnimplementedError('onLoadSettings'),
        onSaveSettings:
            onSaveSettings ??
            (_) async => throw UnimplementedError('onSaveSettings'),
        onSignInRequired: onSignInRequired,
      ),
      'Notifications' => _NotificationsScreen(
        signedIn: hasVerifiedUser,
        onLoadNotifications: onLoadNotifications ?? () async => const [],
        onMarkNotificationRead: onMarkNotificationRead ?? (_) async {},
        onMarkAllNotificationsRead: onMarkAllNotificationsRead ?? () async {},
        onSignInRequired: onSignInRequired,
      ),
      _ => _DetailScreen(title: screen),
    };
  }
}
