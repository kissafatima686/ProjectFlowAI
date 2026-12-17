import 'package:material_ui/material_ui.dart';
import 'package:project_flow_ai/projectflow_ai/domain/project_plan.dart';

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
    required Future<void> Function(ProjectBrief) onGeneratePlan,
  }) {
    return switch (screen) {
      'My Projects' => _ProjectsScreen(
        isMobile: isMobile,
        onNavigate: onNavigate,
      ),
      'AI Project Planner' => _PlannerScreen(onGeneratePlan: onGeneratePlan),
      'AI-Generated Project Plan' => _GeneratedPlanScreen(plan: generatedPlan),
      'Requirements Management' => const _RequirementsScreen(),
      'User Stories Generator' => const _UserStoriesScreen(),
      'Task Management Dashboard' => _TaskBoardScreen(onNavigate: onNavigate),
      'Risk Analysis Dashboard' => const _RiskScreen(),
      'AI Risk Detection' => const _RiskScreen(detection: true),
      'Sprint Dashboard' => _SprintScreen(onNavigate: onNavigate),
      'Sprint Planning' => const _SprintPlanningScreen(),
      'Sprint Reports' => const _AnalyticsScreen(sprint: true),
      'Project Analytics' => const _AnalyticsScreen(),
      'Team Management' => _TeamScreen(isMobile: isMobile),
      'AI Project Assistant' => const _AssistantScreen(),
      _ => _DetailScreen(title: screen),
    };
  }
}
