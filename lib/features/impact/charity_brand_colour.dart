import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Represents the dominant brand colour extracted from a charity logo.
///
/// Monochrome logos (such as black-and-white marks) have [isMonochrome] set to
/// `true` and resolve dynamically to dark charcoal on light backgrounds and
/// crisp off-white on dark backgrounds.
class CharityBrandSwatch {
  static const Color lightModeMonochrome = Color(0xFF1F1F23);
  static const Color darkModeMonochrome = Color(0xFFF4F4F5);

  final Color? color;
  final bool isMonochrome;

  const CharityBrandSwatch.chromatic(Color this.color) : isMonochrome = false;

  const CharityBrandSwatch.monochrome()
      : color = null,
        isMonochrome = true;

  Color resolveForBackground(Color background) {
    if (isMonochrome) {
      return background.computeLuminance() < 0.5
          ? darkModeMonochrome
          : lightModeMonochrome;
    }
    return adaptBrandColourForBackground(color!, background);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CharityBrandSwatch &&
          other.isMonochrome == isMonochrome &&
          other.color == color;

  @override
  int get hashCode => Object.hash(color, isMonochrome);
}

double contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Adjusts a chromatic brand colour so it remains legible against [background]
/// in both light and dark themes while preserving brand hue (e.g. keeping
/// yellow golden in light mode and brightening deep navies in dark mode).
Color adaptBrandColourForBackground(Color color, Color background) {
  final isDark = background.computeLuminance() < 0.5;
  var hsl = HSLColor.fromColor(color);

  if (isDark) {
    while (contrastRatio(hsl.toColor(), background) < 3.0 &&
        hsl.lightness < 0.75) {
      hsl = hsl.withLightness((hsl.lightness + 0.03).clamp(0.0, 0.75));
    }
    return hsl.toColor();
  }

  if (hsl.lightness > 0.62) {
    hsl = hsl.withLightness(0.52);
  }
  while (contrastRatio(hsl.toColor(), background) < 1.45 &&
      hsl.lightness > 0.46) {
    hsl = hsl.withLightness((hsl.lightness - 0.02).clamp(0.46, 1.0));
  }
  return hsl.toColor();
}

/// Samples a decoded logo image on a 48x48 nearest-neighbour grid to determine
/// its primary brand colour, or marks it monochrome when no chromatic ink exists.
Future<CharityBrandSwatch?> extractLogoBrandSwatch(ui.Image image) async {
  final source = image.clone();
  const sampleSize = 48;
  const hueBuckets = 12;
  ui.Picture? picture;
  ui.Image? thumbnail;
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, sampleSize.toDouble(), sampleSize.toDouble()),
      Paint()..filterQuality = FilterQuality.none,
    );
    picture = recorder.endRecording();
    thumbnail = await picture.toImage(sampleSize, sampleSize);
    final bytes =
        await thumbnail.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (bytes == null) {
      return null;
    }

    final bucketVotes = List<double>.filled(hueBuckets, 0);
    final bucketRgbWeights = List<double>.filled(hueBuckets, 0);
    final bucketR = List<double>.filled(hueBuckets, 0);
    final bucketG = List<double>.filled(hueBuckets, 0);
    final bucketB = List<double>.filled(hueBuckets, 0);

    var totalInk = 0.0;
    var chromaticInk = 0.0;
    const pixelCount = sampleSize * sampleSize;

    for (var i = 0; i < pixelCount; i++) {
      final offset = i * 4;
      final a = bytes.getUint8(offset + 3);
      if (a < 64) {
        continue;
      }

      final r = bytes.getUint8(offset);
      final g = bytes.getUint8(offset + 1);
      final b = bytes.getUint8(offset + 2);
      final hsv = HSVColor.fromColor(Color.fromARGB(255, r, g, b));

      // Exclude near-white background fills so logos on white cards are judged by ink.
      if (hsv.saturation < 0.12 && hsv.value > 0.90) {
        continue;
      }

      final alphaWeight = a / 255.0;
      totalInk += alphaWeight;

      if (hsv.saturation < 0.25 || hsv.value < 0.18) {
        continue;
      }

      chromaticInk += alphaWeight;
      final vote = alphaWeight *
          (0.3 + 0.7 * hsv.saturation) *
          (0.3 + 0.7 * hsv.value);
      final rgbWeight =
          alphaWeight * hsv.saturation * hsv.saturation * hsv.value;
      final bucket = (hsv.hue / 30.0).floor() % hueBuckets;

      bucketVotes[bucket] += vote;
      bucketRgbWeights[bucket] += rgbWeight;
      bucketR[bucket] += r * rgbWeight;
      bucketG[bucket] += g * rgbWeight;
      bucketB[bucket] += b * rgbWeight;
    }

    if (totalInk <= 0) {
      return null;
    }

    if (chromaticInk < 6 || (chromaticInk / totalInk) < 0.02) {
      return const CharityBrandSwatch.monochrome();
    }

    var bestBucket = 0;
    for (var i = 1; i < hueBuckets; i++) {
      if (bucketVotes[i] > bucketVotes[bestBucket]) {
        bestBucket = i;
      }
    }

    final weight = bucketRgbWeights[bestBucket];
    if (weight <= 0) {
      return const CharityBrandSwatch.monochrome();
    }

    return CharityBrandSwatch.chromatic(
      Color.fromARGB(
        255,
        (bucketR[bestBucket] / weight).round().clamp(0, 255),
        (bucketG[bestBucket] / weight).round().clamp(0, 255),
        (bucketB[bestBucket] / weight).round().clamp(0, 255),
      ),
    );
  } catch (_) {
    return null;
  } finally {
    thumbnail?.dispose();
    picture?.dispose();
    source.dispose();
  }
}

/// Resolves and caches [CharityBrandSwatch] instances per logo path so each
/// charity logo is sampled at most once per app session.
class CharityBrandColourCache {
  CharityBrandColourCache._();

  static final Map<String, CharityBrandSwatch> _cache = {};
  static final Map<String, Future<CharityBrandSwatch?>> _inFlight = {};

  static CharityBrandSwatch? peek(String cacheKey) => _cache[cacheKey];

  @visibleForTesting
  static void clear() {
    _cache.clear();
    _inFlight.clear();
  }

  static Future<CharityBrandSwatch?> resolve({
    required String cacheKey,
    required ImageProvider provider,
    required ImageConfiguration configuration,
  }) {
    final cached = _cache[cacheKey];
    if (cached != null) {
      return SynchronousFuture<CharityBrandSwatch?>(cached);
    }

    final existing = _inFlight[cacheKey];
    if (existing != null) {
      return existing;
    }

    final completer = Completer<CharityBrandSwatch?>();
    late final ImageStream stream;
    late final ImageStreamListener listener;
    var settled = false;

    void finish(CharityBrandSwatch? swatch) {
      if (settled) {
        return;
      }
      settled = true;
      stream.removeListener(listener);
      _inFlight.remove(cacheKey);
      if (swatch != null) {
        _cache[cacheKey] = swatch;
      }
      if (!completer.isCompleted) {
        completer.complete(swatch);
      }
    }

    listener = ImageStreamListener(
      (ImageInfo frame, bool synchronousCall) async {
        CharityBrandSwatch? swatch;
        try {
          swatch = await extractLogoBrandSwatch(frame.image);
        } finally {
          frame.dispose();
        }
        finish(swatch);
      },
      onError: (Object _, StackTrace? _) => finish(null),
    );

    try {
      stream = provider.resolve(configuration);
      stream.addListener(listener);
    } catch (_) {
      _inFlight.remove(cacheKey);
      return Future<CharityBrandSwatch?>.value(null);
    }

    final future = completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        finish(null);
        return null;
      },
    );
    _inFlight[cacheKey] = future;
    return future;
  }
}
