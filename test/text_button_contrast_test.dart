import 'package:adopals/theme_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

Color textColor(WidgetTester tester, String label) => tester
    .widget<RichText>(find.descendant(of: find.text(label), matching: find.byType(RichText)))
    .text
    .style!
    .color!;

Future<void> pumpButtons(WidgetTester tester, ThemeData theme) => tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Later')),
              OutlinedButton(onPressed: () {}, child: const Text('Save for Home')),
              const TextButton(onPressed: null, child: Text('Submit')),
            ],
          ),
        ),
      ),
    );

void main() {
  for (final entry in ThemeService.themes) {
    final name = entry['value'] as String;

    testWidgets('$name: text buttons are readable on white', (tester) async {
      final theme = ThemeService.themeDataFor(name);
      await pumpButtons(tester, theme);

      expect(theme.colorScheme.surface, Colors.white);
      expect(contrast(textColor(tester, 'Later'), Colors.white), greaterThanOrEqualTo(4.5));
      expect(contrast(textColor(tester, 'Save for Home'), Colors.white), greaterThanOrEqualTo(4.5));
      // A disabled button still looks disabled.
      expect(textColor(tester, 'Submit'), isNot(textColor(tester, 'Later')));
    });

    test('$name: header and filled buttons keep the main colour', () {
      final theme = ThemeService.themeDataFor(name);
      expect(theme.primaryColor, Color(entry['primaryColor'] as int));
      expect(theme.colorScheme.primary.toARGB32(), entry['primaryColor']);
    });

    testWidgets('$name-dark: text buttons keep their colour', (tester) async {
      final theme = ThemeService.themeDataFor('$name-dark');
      await pumpButtons(tester, theme);

      expect(textColor(tester, 'Later'), theme.colorScheme.primary);
      expect(textColor(tester, 'Save for Home'), theme.colorScheme.primary);
    });
  }
}
