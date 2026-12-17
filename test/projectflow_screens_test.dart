import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:project_flow_ai/lab%20final/app/projectflow_screens.dart';

void main() {
  const destinations = [
    'My Projects',
    'AI Project Planner',
    'AI-Generated Project Plan',
    'Requirements Management',
    'User Stories Generator',
    'Task Management Dashboard',
    'Risk Analysis Dashboard',
    'AI Risk Detection',
    'Sprint Dashboard',
    'Sprint Planning',
    'Sprint Reports',
    'Project Analytics',
    'Team Management',
    'AI Project Assistant',
    'Task Details',
    'Acceptance Criteria',
    'Notifications',
    'Settings',
    'Report Generation',
  ];

  for (final width in [390.0, 1440.0]) {
    testWidgets('all project screens render at $width px', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final screen in destinations) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ProjectFlowScreens.build(
                  screen,
                  isMobile: width < 800,
                  onNavigate: (_) {},
                  generatedPlan: null,
                  onGeneratePlan: (_) async {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$screen should render without layout or build errors',
        );
      }
    });
  }
}
