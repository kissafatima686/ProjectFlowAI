import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:project_flow_ai/lab%20final/app/app_shell.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('landing demo opens workspace and navigates to generated plan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    expect(find.textContaining('Your projects.'), findsOneWidget);

    await tester.tap(find.text('Explore live demo'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Alex'), findsOneWidget);

    await tester.tap(find.text('My Projects').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Plan, track, and deliver your team’s most important work.'),
      findsOneWidget,
    );

    await tester.tap(find.text('AI Project Planner').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Inventory Planning Platform',
    );
    await tester.tap(find.text('Generate Project Plan'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Project Plan Draft'), findsOneWidget);
    expect(find.text('Inventory Planning Platform'), findsOneWidget);
    expect(find.textContaining('LOCAL DRAFT'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign-in default text is white on the dark background', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();

    final brandName = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'ProjectFlow',
      ),
    );
    expect(brandName.text.style?.color, Colors.white);

    final heading = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'Welcome back',
      ),
    );
    expect(heading.text.style?.color, Colors.white);

    final quote = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().startsWith('“ProjectFlow helps us'),
      ),
    );
    expect(quote.text.style?.color, Colors.white);
  });

  testWidgets('sign-up onboarding completes into the workspace', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Create your workspace'), findsOneWidget);

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(
      find.text('Welcome to the future of project management.'),
      findsOneWidget,
    );

    for (var step = 0; step < 3; step++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Bring your team along'), findsOneWidget);

    await tester.tap(find.text('Enter workspace'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile landing enters the workspace and opens navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    expect(
      tester.takeException(),
      isNull,
      reason: 'mobile landing should render',
    );
    await tester.ensureVisible(find.text('Explore live demo'));
    await tester.tap(find.text('Explore live demo'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Alex'), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'mobile dashboard should render',
    );

    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    expect(find.text('PixelForge Labs'), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'mobile drawer should render',
    );
    await tester.tap(find.text('My Projects').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Plan, track, and deliver your team’s most important work.'),
      findsOneWidget,
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'mobile projects page should render',
    );
  });
}
