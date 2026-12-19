import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_test_app/lab%20final/app/app_shell.dart';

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
      find.text('View your saved project plans and track their progress.'),
      findsOneWidget,
    );

    await tester.tap(find.text('AI Project Planner').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Inventory Planning Platform',
    );
    await tester.tap(find.text('Create Demo Draft'));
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

  testWidgets('sign-up validates credentials and requires Firebase config', (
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
    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ayesha Khan');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'ayesha@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'different123');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Firebase is not configured'), findsOneWidget);
    expect(find.text('Create your workspace'), findsOneWidget);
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
      find.text('View your saved project plans and track their progress.'),
      findsOneWidget,
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'mobile projects page should render',
    );
  });
}
