import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/Authentication_Screen/login_screen.dart';
import 'package:opalmer_education/core/providers/role_provider.dart';
import 'package:opalmer_education/core/services/secure_storage_service.dart';

String jwt(DateTime expires) {
  String part(Map value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'x'})}.'
      '${part({'exp': expires.millisecondsSinceEpoch ~/ 1000})}.x';
}

void main() {
  final storage = SecureStorageService();
  final later = DateTime.now().add(const Duration(days: 3));
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('each role remembers its own ID and signing out keeps it', () async {
    await storage.saveRememberMe('teacher', 'T-1', true);
    await storage.saveRememberMe('parent', 'P-1', true);
    await storage.saveToken(jwt(later));
    await storage.clearAll();
    expect(await storage.getToken(), isNull);
    expect(await storage.rememberedId('teacher'), 'T-1');
    expect(await storage.rememberedId('parent'), 'P-1');
    expect(await storage.rememberedId('student'), isNull);
  });

  test('a remembered session is restored after the app is closed', () async {
    final token = jwt(later);
    await storage.saveToken(token);
    await storage.saveRememberMe('student', 'S-1', true);
    expect(await storage.restoreSession(), token);
  });

  test('without Remember me the session and ID are gone', () async {
    await storage.saveRememberMe('student', 'S-1', true);
    await storage.saveToken(jwt(later));
    await storage.saveRememberMe('student', 'S-1', false);
    expect(await storage.restoreSession(), isNull);
    expect(await storage.getToken(), isNull);
    expect(await storage.rememberedId('student'), isNull);
  });

  test('an expired session is not restored; an unreadable one is left to '
      'the server', () async {
    await storage.saveToken(
      jwt(DateTime.now().subtract(const Duration(minutes: 1))),
    );
    expect(await storage.restoreSession(), isNull);
    await storage.saveToken('opaque');
    expect(await storage.restoreSession(), 'opaque');
  });

  testWidgets('the sign-in page fills in the ID of its own role', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'remembered_id_teacher': 'T-77',
      'remembered_id_parent': 'P-88',
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          roleProvider.overrideWith(
            (ref) => RoleNotifier()..setRole(UserRole.parent),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('P-88'), findsOneWidget);
    expect(find.text('T-77'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
