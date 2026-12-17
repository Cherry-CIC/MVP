import 'dart:ui' as ui;

import 'package:cherry_mvp/core/config/app_theme.dart';
import 'package:cherry_mvp/features/impact/charity_brand_colour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _drawLogo({
  required Color background,
  required Color mark,
  int size = 32,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..color = background,
  );
  canvas.drawRect(
    Rect.fromLTWH(6, 6, size - 12.0, size - 12.0),
    Paint()..color = mark,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(CharityBrandColourCache.clear);

  test('extracts a yellow primary brand colour from a logo on white', () async {
    final logo = await _drawLogo(
      background: Colors.white,
      mark: const Color(0xFFFFDC00),
    );
    addTearDown(logo.dispose);

    final swatch = await extractLogoBrandSwatch(logo);

    expect(swatch, isNotNull);
    expect(swatch!.isMonochrome, isFalse);
    final hsv = HSVColor.fromColor(swatch.color!);
    expect(hsv.hue, closeTo(52, 8));
    expect(hsv.saturation, greaterThan(0.8));
  });

  test('marks a black-and-white logo (e.g. WWF) as monochrome', () async {
    final logo = await _drawLogo(
      background: Colors.white,
      mark: Colors.black,
    );
    addTearDown(logo.dispose);

    final swatch = await extractLogoBrandSwatch(logo);

    expect(swatch, isNotNull);
    expect(swatch!.isMonochrome, isTrue);
  });

  test('monochrome swatch flips between dark charcoal in light mode and off-white in dark mode', () {
    const swatch = CharityBrandSwatch.monochrome();
    final lightBg = buildTheme(Brightness.light).scaffoldBackgroundColor;
    final darkBg = buildTheme(Brightness.dark).scaffoldBackgroundColor;

    final lightSlice = swatch.resolveForBackground(lightBg);
    final darkSlice = swatch.resolveForBackground(darkBg);

    expect(lightSlice, CharityBrandSwatch.lightModeMonochrome);
    expect(darkSlice, CharityBrandSwatch.darkModeMonochrome);
    expect(contrastRatio(lightSlice, lightBg), greaterThan(10));
    expect(contrastRatio(darkSlice, darkBg), greaterThan(10));
  });

  test('adapts deep navy brand colours for dark mode while preserving yellow hue', () {
    final lightBg = buildTheme(Brightness.light).scaffoldBackgroundColor;
    final darkBg = buildTheme(Brightness.dark).scaffoldBackgroundColor;

    const navySwatch = CharityBrandSwatch.chromatic(Color(0xFF112258));
    final navyOnDark = navySwatch.resolveForBackground(darkBg);
    expect(contrastRatio(navyOnDark, darkBg), greaterThanOrEqualTo(3.0));

    const yellowSwatch = CharityBrandSwatch.chromatic(Color(0xFFFFDC00));
    final yellowOnLight = yellowSwatch.resolveForBackground(lightBg);
    final yellowOnDark = yellowSwatch.resolveForBackground(darkBg);
    expect(HSVColor.fromColor(yellowOnLight).hue, closeTo(52, 8));
    expect(HSVColor.fromColor(yellowOnDark).hue, closeTo(52, 8));
  });
}
