import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/navigation/role_menu.dart';
import 'package:opalmer_education/core/navigation/role_navigation.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/theme/app_theme.dart';
import 'package:opalmer_education/core/widgets/app_back_button.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';

/// A role dashboard (bottom-bar tabs) with a page pushed over it, the way
/// every section opened from Home or More is shown in the real shells.
Future<List<int>> pumpShellWithPushedPage(
  WidgetTester tester,
  String role, {
  bool guarded = false,
}) async {
  final selectedTabs = <int>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          (ref) =>
              UserModel(id: 'user', username: 'Test', role: 'user', type: role),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorObservers: [roleNavigation],
        home: AppShellRoot(
          role: role,
          onHome: () => selectedTabs.add(0),
          onSelectTab: selectedTabs.add,
          child: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: const Text('Dashboard'),
                actions: const [AppHomeButton()],
              ),
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => PopScope<void>(
                        canPop: !guarded,
                        child: Scaffold(
                          appBar: AppBar(
                            title: const Text('Details'),
                            actions: const [AppHomeButton()],
                          ),
                          body: Center(
                            child: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => Scaffold(
                                    appBar: AppBar(
                                      title: const Text('Nested page'),
                                      actions: const [AppHomeButton()],
                                    ),
                                  ),
                                ),
                              ),
                              child: const Text('Open nested page'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: Text('$role dashboard'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('$role dashboard'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open nested page'));
  await tester.pumpAndSettle();
  return selectedTabs;
}

Future<void> chooseFromMenu(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Menu'));
  await tester.pumpAndSettle();
  // Narrow the list so the item is on screen, as a user would by searching.
  await tester.enterText(find.byType(TextField).last, label);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// A bottom-bar tab (other than Home) from the role's own menu list.
(String, int) tabItem(String role) {
  if (role == 'teacher') return ('Classes & students', 1);
  final item = roleMenuItems(
    role,
  ).firstWhere((item) => item.tab != null && item.tab != 0);
  return (item.label, item.tab!);
}

Future<void> tearDownShell(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

void main() {
  for (final role in ['parent', 'student', 'teacher']) {
    testWidgets('$role: Menu is shown beside Home only on pushed pages', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpShellWithPushedPage(tester, role);
      expect(find.text('Nested page'), findsOneWidget);
      expect(find.byTooltip('Menu'), findsOneWidget);
      expect(find.byTooltip('Home'), findsOneWidget);
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Find a tool'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      // Closing the menu leaves the user where they were.
      await tester.tap(find.byTooltip('Close menu').last);
      await tester.pumpAndSettle();
      expect(find.text('Nested page'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tearDownShell(tester);
    });

    testWidgets(
      '$role: choosing a tab from the Menu returns to the dashboard on that tab',
      (tester) async {
        final selected = await pumpShellWithPushedPage(tester, role);
        final (label, tab) = tabItem(role);
        await chooseFromMenu(tester, label);
        expect(selected, [tab]);
        expect(find.text('Nested page'), findsNothing);
        expect(find.text('Details'), findsNothing);
        expect(find.text('$role dashboard'), findsOneWidget);
        // Back on the dashboard the bottom bar is visible, so no Menu action.
        expect(find.byTooltip('Menu'), findsNothing);
        expect(find.text('Return to Home?'), findsNothing);
        await tearDownShell(tester);
      },
    );

    testWidgets(
      '$role: choosing a section from the Menu opens it directly over the dashboard',
      (tester) async {
        final selected = await pumpShellWithPushedPage(tester, role);
        await chooseFromMenu(tester, 'How to use');
        final title = '${role[0].toUpperCase()}${role.substring(1)} guide';
        expect(find.text(title), findsOneWidget);
        expect(find.text('Nested page'), findsNothing);
        expect(find.text('Details'), findsNothing);
        expect(selected, isEmpty);
        // One Back from the section lands on the dashboard, not the old pages.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('$role dashboard'), findsOneWidget);
        await tearDownShell(tester);
      },
    );
  }

  testWidgets('Menu respects a page that blocks leaving (assessment / form)', (
    tester,
  ) async {
    final selected = await pumpShellWithPushedPage(
      tester,
      'student',
      guarded: true,
    );
    final (label, _) = tabItem('student');
    await chooseFromMenu(tester, label);
    expect(find.text('Details'), findsOneWidget);
    expect(selected, isEmpty);
    expect(tester.takeException(), isNull);
    await tearDownShell(tester);
  });
}
