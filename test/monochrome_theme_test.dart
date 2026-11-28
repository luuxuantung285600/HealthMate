import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/core/theme/app_theme.dart';
import 'package:healthmate/core/theme/reference_palette.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';
import 'package:healthmate/features/nutrition/presentation/food_nutrition_panel.dart';

double contrast(Color a, Color b) {
  final lighter = a.computeLuminance();
  final darker = b.computeLuminance();
  return (lighter > darker ? lighter + .05 : darker + .05) /
      (lighter > darker ? darker + .05 : lighter + .05);
}

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    test('neutral roles retain readable text in ${theme.brightness}', () {
      final c = theme.colorScheme;
      final pairs = [
        (c.primary, c.onPrimary),
        (c.primaryContainer, c.onPrimaryContainer),
        (c.secondary, c.onSecondary),
        (c.secondaryContainer, c.onSecondaryContainer),
        (c.tertiary, c.onTertiary),
        (c.tertiaryContainer, c.onTertiaryContainer),
        (c.error, c.onError),
        (c.errorContainer, c.onErrorContainer),
        (c.surface, c.onSurface),
        (c.surfaceContainerHighest, c.onSurfaceVariant),
        (c.inverseSurface, c.onInverseSurface),
        (c.inverseSurface, c.inversePrimary),
      ];
      for (final (background, foreground) in pairs) {
        for (final color in [background, foreground]) {
          expect(color.r, color.g);
          expect(color.g, color.b);
        }
        expect(contrast(background, foreground), greaterThanOrEqualTo(4.5));
      }
      final palette = theme.brightness == Brightness.dark
          ? ReferencePalette.darkMacros
          : ReferencePalette.lightMacros;
      expect(palette.colors.toSet(), hasLength(3));
      for (final color in palette.colors) {
        expect(color.r, color.g);
        expect(color.g, color.b);
        expect(contrast(color, c.surface), greaterThanOrEqualTo(3));
      }
    });
  }

  testWidgets('nutrition stays readable when switching theme with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [AppTheme.light, AppTheme.dark, AppTheme.light]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: FoodNutritionPanel(
                    value: NutritionTotals(
                      kcal: 300,
                      proteinG: 15,
                      carbsG: 30,
                      fatG: 10,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('300'), findsOneWidget);
      for (final label in ['Chất đạm', 'Đường bột', 'Chất béo']) {
        expect(find.text(label), findsOneWidget);
      }
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        if (text.style?.color case final color?) {
          expect(
            contrast(color, theme.colorScheme.surface),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
      expect(tester.takeException(), isNull);
    }
  });
}
