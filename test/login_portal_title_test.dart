import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/Authentication_Screen/login_screen.dart';
import 'package:opalmer_education/core/providers/role_provider.dart';

void main() {
  test('each portal names itself on the sign-in page', () {
    expect(loginTitleFor(UserRole.teacher), 'Teacher Login');
    expect(loginTitleFor(UserRole.parent), 'Parent Login');
    expect(loginTitleFor(UserRole.student), 'Student Login');
    expect(loginTitleFor(UserRole.guest), 'Log In');
  });

  for (final entry in {
    UserRole.teacher: 'Teacher Login',
    UserRole.parent: 'Parent Login',
    UserRole.student: 'Student Login',
  }.entries) {
    testWidgets('login page shows "${entry.value}" without overflow on a '
        'small phone', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 640) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            roleProvider.overrideWith(
              (ref) => RoleNotifier()..setRole(entry.key),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Log In'), findsNothing);
      final error = tester.takeException();
      if (error is FlutterError) fail('$error');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
