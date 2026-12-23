import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:adopals/main.dart';
import 'package:adopals/theme_service.dart';
import 'package:adopals/theme_service_provider.dart';

// Smoke test: the app starts on the onboarding screen with the theme from its
// provider. No Firebase is needed: main() sets that up before runApp, and the
// first screen does not use it.
Widget buildApp(ThemeService themeService) =>
    ThemeServiceProvider(themeService: themeService, child: const MyApp());

void main() {
  testWidgets('app starts on the onboarding screen with the default theme', (tester) async {
    final themeService = ThemeService();
    await tester.pumpWidget(buildApp(themeService));

    expect(find.text('Welcome to Adopals!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Browse pets as guest'), findsOneWidget);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'Adopals');
    expect(app.theme?.primaryColor, themeService.themeData.primaryColor);
  });

  testWidgets('Next moves to the second onboarding page', (tester) async {
    await tester.pumpWidget(buildApp(ThemeService()));

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Adopt a Pet'), findsOneWidget);
    expect(find.text('Previous'), findsOneWidget);
  });

  testWidgets('onboarding promises only what the app has: requests, no chat', (tester) async {
    tester.view.physicalSize = const Size(1206, 2622); // iPhone, portrait
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildApp(ThemeService()));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Ask to Adopt'), findsOneWidget);
    expect(find.textContaining('Chat'), findsNothing);
  });
}
