import 'package:cherry_mvp/core/config/app_theme.dart';
import 'package:cherry_mvp/features/products/widgets/product_quality_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final palette = dark ? ProductQualityLabel.darkColours : ProductQualityLabel.colours;

    test('quality greens are readable and progressively darker in $brightness', () {
      expect(palette.keys, orderedEquals(ProductQualityLabel.colours.keys));
      final theme = buildTheme(brightness);
      var previous = 1.0;
      for (final colour in palette.values) {
        final luminance = colour.computeLuminance();
        expect(luminance, lessThan(previous));
        previous = luminance;
        for (final surface in [theme.scaffoldBackgroundColor, theme.colorScheme.surface]) {
          final background = surface.computeLuminance();
          final contrast = (luminance + .05) / (background + .05);
          expect(dark ? contrast : 1 / contrast, greaterThanOrEqualTo(4.5));
        }
      }
    });

    testWidgets('colours all categories and preserves labels in $brightness', (
      tester,
    ) async {
      final theme = buildTheme(brightness);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                for (final category in ProductQualityLabel.colours.keys)
                  ProductQualityLabel(
                    ' ${category.toLowerCase()} ',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                const ProductQualityLabel('Unknown'),
                const ProductQualityLabel('6/Good'),
              ],
            ),
          ),
        ),
      );
      for (final entry in palette.entries) {
        final text = tester.widget<Text>(
          find.text(' ${entry.key.toLowerCase()} '),
        );
        expect(text.style!.color, entry.value);
        expect(text.style!.fontWeight, FontWeight.w800);
        expect(text.style!.fontSize, 18);
        expect(text.style!.backgroundColor, isNull);
      }
      for (final label in ['Unknown', '6/Good']) {
        final text = tester.widget<Text>(find.text(label));
        expect(text.style!.color, theme.colorScheme.onSurface);
        expect(text.style!.backgroundColor, isNull);
      }
    });
  }
}
