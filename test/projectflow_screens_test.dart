import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_store_api.dart';
import 'package:flutter_test_app/projectflow_ai/application/team_api.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_plan.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_requirement.dart';

import 'package:flutter_test_app/lab%20final/app/projectflow_screens.dart';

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
                  onGeneratePlan: (_, _) async {},
                  hasVerifiedUser: false,
                  onLoadProjects: () async => const [],
                  onOpenProject: (_) {},
                  onSetProjectArchived: (_, _) async {},
                  onDeleteProject: (_) async {},
                  onResumeProject: (_) async => _testProject(),
                  onSignInRequired: () {},
                  onLoadRequirements: (_) async => const [],
                  onGenerateRequirementDrafts: (_) async => const [],
                  onSaveRequirementDrafts: (_, _) async => const [],
                  onCreateRequirement: (_, _) async => _testRequirement(),
                  onUpdateRequirement: (_, _, _) async => _testRequirement(),
                  onDeleteRequirement: (_, _) async {},
                  onLoadTeam: () async => _testTeamWorkspace(),
                  onSetActiveTeamWorkspace: (_) async {},
                  onCreateTeamInvitation: (_) async => '',
                  onCancelTeamInvitation: (_) async {},
                  onRemoveTeamMember: (_) async {},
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

  testWidgets('My Projects shows account sign-in prompt without a user', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProjectFlowScreens.build(
            'My Projects',
            isMobile: true,
            onNavigate: (_) {},
            generatedPlan: null,
            onGeneratePlan: (_, _) async {},
            hasVerifiedUser: false,
            onLoadProjects: () async => throw StateError('must not load'),
            onOpenProject: (_) {},
            onSetProjectArchived: (_, _) async {},
            onDeleteProject: (_) async {},
            onResumeProject: (_) async => _testProject(),
            onSignInRequired: () {},
            onLoadRequirements: (_) async => const [],
            onGenerateRequirementDrafts: (_) async => const [],
            onSaveRequirementDrafts: (_, _) async => const [],
            onCreateRequirement: (_, _) async => _testRequirement(),
            onUpdateRequirement: (_, _, _) async => _testRequirement(),
            onDeleteRequirement: (_, _) async {},
            onLoadTeam: () async => _testTeamWorkspace(),
            onSetActiveTeamWorkspace: (_) async {},
            onCreateTeamInvitation: (_) async => '',
            onCancelTeamInvitation: (_) async {},
            onRemoveTeamMember: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to see your projects'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('My Projects archives, restores, and deletes saved projects', (
    tester,
  ) async {
    var archived = false;
    var deleted = false;
    var resumed = false;
    ProjectPlan? openedPlan;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProjectFlowScreens.build(
            'My Projects',
            isMobile: true,
            onNavigate: (_) {},
            generatedPlan: null,
            onGeneratePlan: (_, _) async {},
            hasVerifiedUser: true,
            onLoadProjects: () async => deleted
                ? const []
                : [
                    _testProject(
                      status: ProjectPlanStatus.incomplete,
                      archivedAt: archived ? DateTime(2026, 1, 1) : null,
                    ),
                  ],
            onOpenProject: (plan) => openedPlan = plan,
            onSetProjectArchived: (_, value) async => archived = value,
            onDeleteProject: (_) async => deleted = true,
            onResumeProject: (_) async {
              resumed = true;
              return _testProject();
            },
            onSignInRequired: () {},
            onLoadRequirements: (_) async => const [],
            onGenerateRequirementDrafts: (_) async => const [],
            onSaveRequirementDrafts: (_, _) async => const [],
            onCreateRequirement: (_, _) async => _testRequirement(),
            onUpdateRequirement: (_, _, _) async => _testRequirement(),
            onDeleteRequirement: (_, _) async {},
            onLoadTeam: () async => _testTeamWorkspace(),
            onSetActiveTeamWorkspace: (_) async {},
            onCreateTeamInvitation: (_) async => '',
            onCancelTeamInvitation: (_) async {},
            onRemoveTeamMember: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inventory Platform'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(resumed, isTrue);
    expect(openedPlan?.status, ProjectPlanStatus.complete);

    await tester.tap(find.byTooltip('Project actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive project'));
    await tester.pumpAndSettle();
    expect(archived, isTrue);
    expect(find.text('No saved projects yet.'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archived').last);
    await tester.pumpAndSettle();
    expect(find.text('Inventory Platform'), findsOneWidget);

    await tester.tap(find.byTooltip('Project actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore project'));
    await tester.pumpAndSettle();
    expect(archived, isFalse);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Project actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();
    expect(find.text('Delete project permanently?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleted, isFalse);

    await tester.tap(find.byTooltip('Project actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently').last);
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
    expect(find.text('No saved projects yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Planner links to saved partial work after a stream failure', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProjectFlowScreens.build(
              'AI Project Planner',
              isMobile: true,
              onNavigate: (_) {},
              generatedPlan: null,
              onGeneratePlan: (_, _) async {
                throw const ProjectStoreApiException(
                  'Plan generation stopped.',
                  projectId: 'partial-123',
                );
              },
              hasVerifiedUser: true,
              onLoadProjects: () async => const [],
              onOpenProject: (_) {},
              onSetProjectArchived: (_, _) async {},
              onDeleteProject: (_) async {},
              onResumeProject: (_) async => _testProject(),
              onSignInRequired: () {},
              onLoadRequirements: (_) async => const [],
              onGenerateRequirementDrafts: (_) async => const [],
              onSaveRequirementDrafts: (_, _) async => const [],
              onCreateRequirement: (_, _) async => _testRequirement(),
              onUpdateRequirement: (_, _, _) async => _testRequirement(),
              onDeleteRequirement: (_, _) async {},
              onLoadTeam: () async => _testTeamWorkspace(),
              onSetActiveTeamWorkspace: (_) async {},
              onCreateTeamInvitation: (_) async => '',
              onCancelTeamInvitation: (_) async {},
              onRemoveTeamMember: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generate AI Project Plan'));
    await tester.tap(find.text('Generate AI Project Plan'));
    await tester.pumpAndSettle();

    expect(find.text('Plan generation stopped.'), findsOneWidget);
    expect(find.text('Open My Projects to resume'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Requirements reviews AI drafts before saving them', (
    tester,
  ) async {
    var draftsSaved = false;
    const suggestion = RequirementDraft(
      title: 'Track stock quantities',
      description: 'The application tracks available inventory quantities.',
      type: 'Functional',
      priority: 'Must have',
    );
    const savedRequirement = ProjectRequirement(
      id: 'req-abcdef123456',
      title: 'Track stock quantities',
      description: 'The application tracks available inventory quantities.',
      type: 'Functional',
      priority: 'Must have',
      status: 'Draft',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProjectFlowScreens.build(
              'Requirements Management',
              isMobile: true,
              onNavigate: (_) {},
              generatedPlan: null,
              onGeneratePlan: (_, _) async {},
              hasVerifiedUser: true,
              onLoadProjects: () async => [_testProject()],
              onOpenProject: (_) {},
              onSetProjectArchived: (_, _) async {},
              onDeleteProject: (_) async {},
              onResumeProject: (_) async => _testProject(),
              onSignInRequired: () {},
              onLoadRequirements: (_) async =>
                  draftsSaved ? [savedRequirement] : const [],
              onGenerateRequirementDrafts: (_) async => [suggestion],
              onSaveRequirementDrafts: (_, requirements) async {
                expect(requirements, [suggestion]);
                draftsSaved = true;
                return [savedRequirement];
              },
              onCreateRequirement: (_, _) async => savedRequirement,
              onUpdateRequirement: (_, _, _) async => savedRequirement,
              onDeleteRequirement: (_, _) async {},
              onLoadTeam: () async => _testTeamWorkspace(),
              onSetActiveTeamWorkspace: (_) async {},
              onCreateTeamInvitation: (_) async => '',
              onCancelTeamInvitation: (_) async {},
              onRemoveTeamMember: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No requirements for this project yet.'), findsOneWidget);

    await tester.ensureVisible(find.text('AI Generate'));
    await tester.tap(find.text('AI Generate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Review 1 AI suggestions'), findsOneWidget);
    expect(draftsSaved, isFalse);

    await tester.tap(find.text('Save all as drafts'));
    await tester.pumpAndSettle();
    expect(draftsSaved, isTrue);
    expect(find.text('Track stock quantities'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Requirements can be added manually to the selected project', (
    tester,
  ) async {
    var saved = false;
    const requirement = ProjectRequirement(
      id: 'req-abcdef123456',
      title: 'Track stock quantities',
      description: 'The application tracks available inventory quantities.',
      type: 'Functional',
      priority: 'Must have',
      status: 'Draft',
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProjectFlowScreens.build(
              'Requirements Management',
              isMobile: true,
              onNavigate: (_) {},
              generatedPlan: null,
              onGeneratePlan: (_, _) async {},
              hasVerifiedUser: true,
              onLoadProjects: () async => [_testProject()],
              onOpenProject: (_) {},
              onSetProjectArchived: (_, _) async {},
              onDeleteProject: (_) async {},
              onResumeProject: (_) async => _testProject(),
              onSignInRequired: () {},
              onLoadRequirements: (_) async => saved ? [requirement] : const [],
              onGenerateRequirementDrafts: (_) async => const [],
              onSaveRequirementDrafts: (_, _) async => const [],
              onCreateRequirement: (_, draft) async {
                expect(draft.title, 'Track stock quantities');
                saved = true;
                return requirement;
              },
              onUpdateRequirement: (_, _, _) async => requirement,
              onDeleteRequirement: (_, _) async {},
              onLoadTeam: () async => _testTeamWorkspace(),
              onSetActiveTeamWorkspace: (_) async {},
              onCreateTeamInvitation: (_) async => '',
              onCancelTeamInvitation: (_) async {},
              onRemoveTeamMember: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add requirement'));
    await tester.tap(find.text('Add requirement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Track stock quantities',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'The application tracks available inventory quantities.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved, isTrue);
    expect(find.text('Track stock quantities'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Team screen displays workspace members and removes a member', (
    tester,
  ) async {
    String? removedMember;
    const team = TeamWorkspace(
      id: 'workspace-1',
      name: 'ProjectFlow',
      role: 'owner',
      workspaces: [
        WorkspaceChoice(id: 'workspace-1', name: 'ProjectFlow', role: 'owner'),
      ],
      members: [
        TeamMember(
          uid: 'owner-1',
          email: 'owner@example.com',
          fullName: 'Workspace Owner',
          role: 'owner',
        ),
        TeamMember(
          uid: 'member-1',
          email: 'member@example.com',
          fullName: 'Team Member',
          role: 'member',
        ),
      ],
      invitations: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProjectFlowScreens.build(
            'Team Management',
            isMobile: true,
            onNavigate: (_) {},
            generatedPlan: null,
            onGeneratePlan: (_, _) async {},
            hasVerifiedUser: true,
            onLoadProjects: () async => const [],
            onOpenProject: (_) {},
            onSetProjectArchived: (_, _) async {},
            onDeleteProject: (_) async {},
            onResumeProject: (_) async => _testProject(),
            onSignInRequired: () {},
            onLoadRequirements: (_) async => const [],
            onGenerateRequirementDrafts: (_) async => const [],
            onSaveRequirementDrafts: (_, _) async => const [],
            onCreateRequirement: (_, _) async => _testRequirement(),
            onUpdateRequirement: (_, _, _) async => _testRequirement(),
            onDeleteRequirement: (_, _) async {},
            onLoadTeam: () async => team,
            onSetActiveTeamWorkspace: (_) async {},
            onCreateTeamInvitation: (_) async => '',
            onCancelTeamInvitation: (_) async {},
            onRemoveTeamMember: (memberId) async {
              removedMember = memberId;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Workspace Owner'), findsOneWidget);
    expect(find.text('member@example.com'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove member'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(removedMember, 'member-1');
    expect(tester.takeException(), isNull);
  });
}

ProjectPlan _testProject({
  String id = 'project-1',
  ProjectPlanStatus status = ProjectPlanStatus.complete,
  DateTime? archivedAt,
}) => ProjectPlan(
  projectId: id,
  status: status,
  archivedAt: archivedAt,
  brief: const ProjectBrief(
    name: 'Inventory Platform',
    description: 'Plan an inventory platform.',
    projectType: 'Software development',
    estimatedDuration: '1–3 months',
    teamSize: '1–5 people',
    deliveryApproach: 'Agile / Scrum',
    objectives: 'Track inventory.',
    technologies: ['Flutter'],
  ),
  phases: const [
    ProjectPlanPhase(
      title: 'Discovery',
      outcome: 'Understand the requirements.',
      tasks: ['Interview users', 'Write requirements'],
    ),
  ],
  assumptions: const ['The team is available.'],
);

ProjectRequirement _testRequirement() => const ProjectRequirement(
  id: 'requirement-123',
  title: 'Track stock quantities',
  description: 'The application tracks available inventory.',
  type: 'Functional',
  priority: 'Must have',
  status: 'Draft',
);

TeamWorkspace _testTeamWorkspace() => const TeamWorkspace(
  id: 'workspace-1',
  name: 'Test workspace',
  role: 'owner',
  workspaces: [
    WorkspaceChoice(id: 'workspace-1', name: 'Test workspace', role: 'owner'),
  ],
  members: [],
  invitations: [],
);
