import 'dart:async';

import 'package:adopals/app_update.dart';
import 'package:adopals/update_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int newest;
  late DateTime now;
  late int opened;
  late bool storeOpens;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    newest = 4;
    now = DateTime(2026, 12, 23, 10);
    opened = 0;
    storeOpens = true;
  });

  late AppUpdate update;

  Future<void> show(WidgetTester tester, {bool active = true}) async {
    await tester.pumpWidget(MaterialApp(
      home: UpdateNotice(
        appName: 'Adopals',
        active: active,
        update: update,
        child: const Scaffold(body: Text('Pets')),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, {bool active = true}) async {
    update = AppUpdate(
      readInstalled: () async => const InstalledApp(
          package: 'com.solidevelectrosoft.adopals',
          versionCode: 3,
          versionName: '1.0.0',
          installer: 'com.sec.android.app.samsungapps'),
      fetch: (_) async =>
          '{"package":"com.solidevelectrosoft.adopals","galaxy":{"versionCode":$newest,"versionName":"1.1.0"}}',
      openLink: (_) async {
        opened++;
        return storeOpens;
      },
      now: () => now,
    );
    await show(tester, active: active);
  }

  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  final title = find.text('New version available');

  testWidgets('shows both versions, Update and Later', (tester) async {
    await pump(tester);
    expect(title, findsOneWidget);
    expect(find.text('Adopals 1.1.0 is ready. You have 1.0.0.'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
  });

  testWidgets('nothing shows when the app is up to date', (tester) async {
    newest = 3;
    await pump(tester);
    expect(title, findsNothing);
    expect(find.text('Pets'), findsOneWidget);
  });

  testWidgets('Later closes it for today and opens nothing; tomorrow it is back',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(opened, 0);

    now = now.add(const Duration(hours: 5));
    await leaveAndReturn(tester);
    expect(title, findsNothing);

    now = DateTime(2026, 12, 24, 9);
    await leaveAndReturn(tester);
    expect(title, findsOneWidget);
  });

  testWidgets('the back button counts as Later', (tester) async {
    await pump(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    now = now.add(const Duration(hours: 5));
    await leaveAndReturn(tester);
    expect(title, findsNothing);
  });

  testWidgets('Update opens the store and does not ask again on return',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    now = now.add(const Duration(hours: 2));
    await leaveAndReturn(tester);
    expect(title, findsNothing);
  });

  testWidgets('a store that does not open gives a message', (tester) async {
    storeOpens = false;
    await pump(tester);
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not open Galaxy Store'), findsOneWidget);
  });

  testWidgets('coming back while it is open does not stack a second one',
      (tester) async {
    await pump(tester);
    now = now.add(const Duration(hours: 2));
    await leaveAndReturn(tester);
    expect(title, findsOneWidget);
  });

  testWidgets('waits while a form is open and shows after it', (tester) async {
    await pump(tester, active: false);
    await leaveAndReturn(tester);
    expect(title, findsNothing);

    await show(tester);
    expect(title, findsOneWidget);
  });

  testWidgets('a form opened during the check holds the answer back',
      (tester) async {
    final answer = Completer<String>();
    await pump(tester, active: false);
    update = AppUpdate(
      readInstalled: () async => const InstalledApp(
          package: 'com.solidevelectrosoft.adopals',
          versionCode: 3,
          versionName: '1.0.0',
          installer: 'com.sec.android.app.samsungapps'),
      fetch: (_) => answer.future,
      now: () => now,
    );
    await tester.pumpWidget(const SizedBox());
    await show(tester);
    await show(tester, active: false);
    answer.complete('{"package":"com.solidevelectrosoft.adopals",'
        '"galaxy":{"versionCode":4,"versionName":"1.1.0"}}');
    await tester.pumpAndSettle();
    expect(title, findsNothing);

    await show(tester);
    expect(title, findsOneWidget);
  });
}
