import '../domain/project_plan.dart';

abstract interface class ProjectPlanGenerator {
  Future<ProjectPlan> generate(ProjectBrief brief);
}

class LocalProjectPlanGenerator implements ProjectPlanGenerator {
  const LocalProjectPlanGenerator();

  @override
  Future<ProjectPlan> generate(ProjectBrief brief) async {
    if (brief.name.trim().isEmpty) {
      throw ArgumentError.value(brief.name, 'name', 'Must not be empty.');
    }
    if (brief.description.trim().isEmpty) {
      throw ArgumentError.value(
        brief.description,
        'description',
        'Must not be empty.',
      );
    }
    if (brief.objectives.trim().isEmpty) {
      throw ArgumentError.value(
        brief.objectives,
        'objectives',
        'Must not be empty.',
      );
    }

    final technologies = brief.technologies.isEmpty
        ? 'the agreed technology stack'
        : brief.technologies.join(', ');

    return ProjectPlan(
      brief: brief,
      phases: [
        ProjectPlanPhase(
          title: 'Discovery & Scope',
          outcome: 'Agree on the MVP boundaries and success measures.',
          tasks: [
            'Confirm the objective: ${brief.objectives.trim()}',
            'Review the project brief with the delivery team.',
          ],
        ),
        ProjectPlanPhase(
          title: 'Requirements & Design',
          outcome: 'Turn the project brief into testable requirements.',
          tasks: [
            'Define user roles and primary workflows for ${brief.projectType}.',
            'Write acceptance criteria for the highest-priority requirements.',
          ],
        ),
        ProjectPlanPhase(
          title: 'Build & Validate',
          outcome: 'Deliver and validate the highest-priority workflows.',
          tasks: [
            'Plan implementation using $technologies.',
            'Review progress through the ${brief.deliveryApproach} workflow.',
          ],
        ),
        ProjectPlanPhase(
          title: 'Release & Learn',
          outcome: 'Prepare a release and measure it against the objectives.',
          tasks: [
            'Create a release checklist for the ${brief.estimatedDuration} timeline.',
            'Review delivery capacity for a team of ${brief.teamSize}.',
          ],
        ),
      ],
      assumptions: const [
        'This is a local draft, not an AI-generated or validated delivery plan.',
        'Confirm scope, estimates, and team capacity before committing dates.',
      ],
    );
  }
}
