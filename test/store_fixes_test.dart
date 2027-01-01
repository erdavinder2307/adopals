// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:adopals/account_deletion.dart';
import 'package:adopals/legal_links.dart';
import 'package:adopals/models/pet_model.dart';
import 'package:adopals/screens/authentication/login_screen.dart';
import 'package:adopals/screens/buyer_profile_screen.dart';
import 'package:adopals/screens/pet_details_screen.dart';
import 'package:adopals/theme_service.dart';
import 'package:adopals/theme_service_provider.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import 'support/fake_auth.dart';
import 'support/fake_firestore.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

class NoConnectionGoogleSignIn extends GoogleSignInPlatform {
  @override
  Future<void> initWithParams(SignInInitParameters params) async {}

  @override
  Future<GoogleSignInUserData?> signIn() => throw PlatformException(code: 'network_error');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAuth auth;

  setUpAll(() async {
    auth = await setUpFakeAuth();
    FirebaseFirestorePlatform.instance = FakeFirestore({
      'pets': {
        'p': {'createdBy': 'giver'},
      },
      'users': {
        'giver': {'name': 'Happy Paws Animal Shelter'},
      },
    });
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    auth.user = null;
  });

  Future<void> open(WidgetTester tester, Widget screen, {String theme = 'default-theme'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ThemeServiceProvider(
      themeService: ThemeService(),
      child: MaterialApp(theme: ThemeService.themeDataFor(theme), home: screen),
    ));
    await tester.pumpAndSettle();
  }

  group('sign-in page', () {
    for (final entry in ThemeService.themes) {
      for (final theme in ['${entry['value']}', '${entry['value']}-dark']) {
        testWidgets('$theme: texts and boxes can be read', (tester) async {
          await open(tester, const LoginScreen(), theme: theme);
          await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'adopter@example.com');
          // The label of the box in use has the theme's main colour.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          final page = tester.widget<Material>(
              find.descendant(of: find.byType(Scaffold), matching: find.byType(Material)).first);
          for (final label in [
            "Let's dive Into your Account", 'Email', 'Password', 'Remember me', 'By continuing you agree to our ',
            'Terms', 'Privacy Policy', 'Browse pets as guest',
          ]) {
            final text = tester.widget<RichText>(
                find.descendant(of: find.text(label), matching: find.byType(RichText), matchRoot: true).first);
            expect(contrast(Color.alphaBlend(text.text.style!.color!, page.color!), page.color!),
                greaterThanOrEqualTo(4.5),
                reason: label);
          }
          final typed = tester.widget<EditableText>(find.byType(EditableText).first);
          expect(contrast(typed.style.color!, page.color!), greaterThanOrEqualTo(4.5), reason: 'typed text');
        });
      }
    }

    for (final entry in ThemeService.themes) {
      for (final theme in ['${entry['value']}', '${entry['value']}-dark']) {
        final dark = theme.endsWith('-dark');

        testWidgets('$theme: the status bar icons stand out from the page', (tester) async {
          // The page before it, like the pet list, leaves icons that do not suit this page.
          await open(
              tester,
              Scaffold(
                appBar: AppBar(systemOverlayStyle: dark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light),
              ),
              theme: theme);
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .push(MaterialPageRoute<void>(builder: (_) => const LoginScreen()));
          await tester.pumpAndSettle();
          final style = SystemChrome.latestStyle!;
          // iOS reads the brightness of the bar, Android the brightness of the icons.
          expect(style.statusBarBrightness, dark ? Brightness.dark : Brightness.light);
          expect(style.statusBarIconBrightness, dark ? Brightness.light : Brightness.dark);
        });

        testWidgets('$theme: "Send Reset Link" looks like the sign-in button', (tester) async {
          await open(tester, const LoginScreen(), theme: theme);
          await tester.tap(find.text('Forgot Password?'));
          await tester.pumpAndSettle();
          final button = find.widgetWithText(ElevatedButton, 'Send Reset Link');
          final fill = tester
              .widget<Material>(find.descendant(of: button, matching: find.byType(Material)).first)
              .color!;
          final text = tester.widget<RichText>(find.descendant(of: button, matching: find.byType(RichText)).first);
          expect(fill, Colors.purple);
          expect(contrast(text.text.style!.color!, fill), greaterThanOrEqualTo(4.5));
        });

        testWidgets('$theme: the label of the box in use can be read', (tester) async {
          await open(tester, const LoginScreen(), theme: theme);
          await tester.tap(find.widgetWithText(TextFormField, 'Password'));
          await tester.pumpAndSettle();
          final page = tester.widget<Material>(
              find.descendant(of: find.byType(Scaffold), matching: find.byType(Material)).first);
          final label = tester.widget<RichText>(
              find.descendant(of: find.text('Password'), matching: find.byType(RichText), matchRoot: true).first);
          expect(contrast(label.text.style!.color!, page.color!), greaterThanOrEqualTo(4.5));
        });
      }
    }

    testWidgets('a Google sign-in without a connection says so', (tester) async {
      GoogleSignInPlatform.instance = NoConnectionGoogleSignIn();
      await open(tester, const LoginScreen());
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Google sign-in did not work'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  for (final (status, label) in [('Sale', 'Adoption (with Fees)'), ('Adoption', 'Adoption'), (null, 'Adoption')]) {
    testWidgets('a pet saved as $status without a fee breakdown shows "$label"', (tester) async {
      auth.user = FakeUser(auth);
      final pet = PetModel.fromMap({'name': 'Bruno', 'price': 500, 'saleOrAdoptionStatus': status}, 'p');
      await open(tester, PetDetailsScreen(pet: pet));
      expect(find.text(label), findsOneWidget);
      expect(find.text('Sale'), findsNothing);
      expect(find.text('₹500'), findsOneWidget);
    });
  }

  testWidgets('the profile page links to help', (tester) async {
    await open(tester, const BuyerProfileScreen());
    expect(find.widgetWithText(ListTile, 'Help and contact'), findsOneWidget);
    expect(supportUrl, 'https://adopals.com/support');
  });

  test('deleting an account does not ask people to write an email', () {
    expect(accountDeletionText, isNot(contains('@')));
    expect(accountDeletionText, isNot(contains('write to')));
  });

  test('the privacy manifest lists the message to the giver', () {
    expect(File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync(),
        contains('NSPrivacyCollectedDataTypeEmailsOrTextMessages'));
  });
}
