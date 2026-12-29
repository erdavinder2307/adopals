// ignore_for_file: depend_on_referenced_packages
import 'package:adopals/main.dart';
import 'package:adopals/theme_service.dart';
import 'package:adopals/theme_service_provider.dart';
import 'package:adopals/update_notice.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nobody is signed in: the visitor browses as a guest.
class _SignedOut extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({dynamic currentUser, String? languageCode}) => this;

  @override
  UserPlatform? get currentUser => null;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _SignedOut();
  });

  testWidgets('the update notice may show on the pet list only: not at the start, not over a page or a dialog',
      (tester) async {
    await tester.pumpWidget(ThemeServiceProvider(themeService: ThemeService(), child: const MyApp()));
    final notice = find.byType(UpdateNotice, skipOffstage: false);
    expect(notice, findsNothing);

    // The pets are not mocked, so the list keeps its spinner: pumpAndSettle would never end.
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.tap(find.text('Browse pets as guest'));
    await settle();
    bool active() => tester.widget<UpdateNotice>(notice).active;
    expect(active(), isTrue);
    final screen = tester.widget<UpdateNotice>(notice).child;

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Pet page'))));
    await settle();
    expect(find.text('Pet page'), findsOneWidget);
    expect(active(), isFalse);

    navigator.pop();
    await settle();
    expect(active(), isTrue);

    showDialog<void>(
      context: tester.element(notice),
      builder: (_) => const AlertDialog(content: Text('Dialog')),
    );
    await settle();
    expect(active(), isFalse);

    // None of this rebuilt the pet list.
    expect(tester.widget<UpdateNotice>(notice).child, same(screen));
  });
}
