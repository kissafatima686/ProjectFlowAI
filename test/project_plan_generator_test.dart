import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_app/projectflow_ai/application/project_plan_generator.dart';
import 'package:flutter_test_app/projectflow_ai/domain/project_plan.dart';

void main() {
  const generator = LocalProjectPlanGenerator();

  test('builds a structured draft from the submitted project brief', () async {
    const brief = ProjectBrief(
      name: 'Inventory Planning Platform',
      description: 'Help small teams track stock and forecast replenishment.',
      projectType: 'Software development',
      estimatedDuration: '3–6 months',
      teamSize: '6–10 people',
      deliveryApproach: 'Agile / Scrum',
      objectives: 'Reduce stock-outs by 20%.',
      technologies: ['Flutter', 'Dart'],
    );

    final plan = await generator.generate(brief);

    expect(plan.brief, same(brief));
    expect(plan.phases, hasLength(4));
    expect(
      plan.phases.first.tasks.first,
      contains('Reduce stock-outs by 20%.'),
    );
    expect(plan.phases[2].tasks.first, contains('Flutter, Dart'));
    expect(plan.assumptions, isNotEmpty);
  });

  test('rejects briefs without a project name', () {
    const brief = ProjectBrief(
      name: ' ',
      description: 'A project description.',
      projectType: 'Software development',
      estimatedDuration: '1–3 months',
      teamSize: '1–5 people',
      deliveryApproach: 'Kanban',
      objectives: 'Ship an MVP.',
      technologies: [],
    );

    expect(() => generator.generate(brief), throwsArgumentError);
  });
}
