part of '../projectflow_screens.dart';

class _GeneratedPlanScreen extends StatelessWidget {
  const _GeneratedPlanScreen({required this.plan});

  final ProjectPlan? plan;

  @override
  Widget build(BuildContext context) {
    final currentPlan = plan;
    final isSaved = currentPlan?.projectId != null;
    if (currentPlan == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PageHeader(
            title: 'Project Plan Draft',
            subtitle: 'Create a plan from your project brief.',
          ),
          SizedBox(height: 18),
          _FlowCard(
            child: Text(
              'No plan yet. Open AI Project Planner and submit a project brief '
              'to create a local draft.',
              style: TextStyle(color: _muted, fontSize: 10, height: 1.6),
            ),
          ),
        ],
      );
    }

    final brief = currentPlan.brief;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: isSaved ? 'Saved Project Plan' : 'Project Plan Draft',
          subtitle: isSaved
              ? 'Review the complete plan saved to your ProjectFlow account.'
              : 'A structured local draft based on your submitted project brief.',
        ),
        const SizedBox(height: 18),
        _FlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Badge(
                isSaved
                    ? 'SAVED TO YOUR ACCOUNT'
                    : 'LOCAL DRAFT · AI NOT CONNECTED',
                color: isSaved ? _green : _amber,
              ),
              const SizedBox(height: 12),
              Text(
                brief.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                brief.description,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 10,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 22,
                runSpacing: 12,
                children: [
                  _Fact('Project type', brief.projectType),
                  _Fact('Duration', brief.estimatedDuration),
                  _Fact('Team size', brief.teamSize),
                  _Fact('Approach', brief.deliveryApproach),
                ],
              ),
              const SizedBox(height: 16),
              const _Eyebrow('OBJECTIVES'),
              const SizedBox(height: 6),
              Text(
                brief.objectives,
                style: const TextStyle(fontSize: 10, height: 1.5),
              ),
              if (brief.technologies.isNotEmpty) ...[
                const SizedBox(height: 16),
                const _Eyebrow('TECHNOLOGY STACK'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final technology in brief.technologies)
                      Chip(
                        label: Text(
                          technology,
                          style: const TextStyle(fontSize: 9),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _FlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardHeading(
                title: 'Suggested phases',
                subtitle: 'The phases generated for this project plan.',
              ),
              const SizedBox(height: 12),
              for (var index = 0; index < currentPlan.phases.length; index++)
                _PlanPhaseCard(
                  phase: currentPlan.phases[index],
                  number: index + 1,
                  isLast: index == currentPlan.phases.length - 1,
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _FlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CardHeading(
                title: 'Assumptions to review',
                subtitle: isSaved
                    ? 'Review these assumptions as your project evolves.'
                    : 'This local draft does not estimate or validate delivery.',
              ),
              const SizedBox(height: 8),
              for (final assumption in currentPlan.assumptions)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline, color: _amber, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          assumption,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 9,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanPhaseCard extends StatelessWidget {
  const _PlanPhaseCard({
    required this.phase,
    required this.number,
    required this.isLast,
  });

  final ProjectPlanPhase phase;
  final int number;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: _purple.withValues(alpha: 0.18),
            child: Text(
              number.toString().padLeft(2, '0'),
              style: const TextStyle(fontSize: 8, color: _text),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phase.title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  phase.outcome,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 9,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                for (final task in phase.tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.arrow_right, color: _cyan, size: 15),
                        Expanded(
                          child: Text(
                            task,
                            style: const TextStyle(fontSize: 9, height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
