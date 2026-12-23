import 'package:adopals/screens/authentication/login_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAuth auth;

  setUpAll(() async => auth = await setUpFakeAuth());
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    auth.createdAccounts.clear();
    auth.createError = null;
  });

  Future<void> signUp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1206, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      routes: {'/dashboard': (context) => const Scaffold(body: Text('PET LIST'))},
      home: const LoginScreen(),
    ));
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'new.adopter@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'example-1');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm Password'), 'example-1');
    await tester.ensureVisible(find.text('SIGN UP'));
    await tester.tap(find.text('SIGN UP'));
    await tester.pumpAndSettle();
  }

  testWidgets('a new email account opens the pet list', (tester) async {
    await signUp(tester);

    expect(auth.createdAccounts, ['new.adopter@example.com']);
    expect(find.text('PET LIST'), findsOneWidget);
    expect(find.text('SIGN UP'), findsNothing);
  });

  testWidgets('a refused sign-up stays on the form and shows the reason', (tester) async {
    auth.createError = FirebaseAuthException(code: 'email-already-in-use', message: 'This email is already in use.');
    await signUp(tester);

    expect(find.text('This email is already in use.'), findsOneWidget);
    expect(find.text('PET LIST'), findsNothing);
    expect(find.text('SIGN UP'), findsOneWidget);
  });
}
