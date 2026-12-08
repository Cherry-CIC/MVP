import 'dart:ui';

/// Samples a decoded logo without retaining the caller's image handle.
Future<Color> sampleLogoEdgeColour(Image image) async {
  final source = image.clone();
  // Sample each side equally and keep thin borders separate from the lettering.
  const size = 32;
  Picture? picture;
  Image? thumbnail;
  try {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final width = source.width.toDouble();
    final height = source.height.toDouble();
    final edges = [
      Rect.fromLTWH(0, 0, width, 1),
      Rect.fromLTWH(0, height - 1, width, 1),
      Rect.fromLTWH(0, 0, 1, height),
      Rect.fromLTWH(width - 1, 0, 1, height),
    ];
    final paint = Paint()..filterQuality = FilterQuality.none;
    // Stack two horizontal strips above two vertical strips in one tiny readback.
    for (var i = 0; i < edges.length; i++) {
      final target = i < 2
          ? Rect.fromLTWH(0, i.toDouble(), size.toDouble(), 1)
          : Rect.fromLTWH((i - 2).toDouble(), 2, 1, size.toDouble());
      canvas.drawImageRect(source, edges[i], target, paint);
    }
    // Use the space beside the edge strips for the visible mark. Both
    // decisions then use the same small readback from the decoded image.
    final mark = Rect.fromLTWH(2, 2, size.toDouble(), size.toDouble());
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, width, height),
      mark,
      Paint()..filterQuality = FilterQuality.medium,
    );
    picture = recorder.endRecording();
    thumbnail = await picture.toImage(size + 2, size + 2);
    final stride = thumbnail.width;
    final bytes = await thumbnail.toByteData(format: ImageByteFormat.rawStraightRgba);
    if (bytes == null) return const Color(0xFFFFFFFF);

    final pixels = <(int, int, int)>[];
    var transparentSamples = 0;
    void sample(int x, int y) {
      final offset = (y * stride + x) * 4;
      final alpha = bytes.getUint8(offset + 3);
      if (alpha < 32) transparentSamples++;
      if (alpha < 245) return;
      pixels.add((bytes.getUint8(offset), bytes.getUint8(offset + 1), bytes.getUint8(offset + 2)));
    }

    for (var i = 0; i < size; i++) {
      sample(i, 0);
      sample(i, 1);
      sample(0, i + 2);
      sample(1, i + 2);
    }
    // Require three quarters of the whole perimeter, counting transparency
    // against agreement. The median resists small marks and JPEG noise.
    const minAgreement = 4 * size * 3 ~/ 4;
    if (transparentSamples > 2 * size) {
      var visibleWeight = 0;
      var paleWeight = 0;
      for (var y = 2; y < size + 2; y++) {
        for (var x = 2; x < size + 2; x++) {
          final offset = (y * stride + x) * 4;
          final alpha = bytes.getUint8(offset + 3);
          if (alpha == 0) continue;
          final ink = Color.fromARGB(
            255,
            bytes.getUint8(offset),
            bytes.getUint8(offset + 1),
            bytes.getUint8(offset + 2),
          );
          visibleWeight += alpha;
          // Luminance above 0.30 gives less than 3:1 contrast on white.
          if (ink.computeLuminance() > 0.30) paleWeight += alpha;
        }
      }
      if (visibleWeight > 0 && paleWeight * 4 >= visibleWeight * 3) return const Color(0xFF282828);
    }
    if (pixels.length < minAgreement) return const Color(0xFFFFFFFF);
    int median(Iterable<int> channels) => (channels.toList()..sort())[pixels.length ~/ 2];
    final r = median(pixels.map((p) => p.$1));
    final g = median(pixels.map((p) => p.$2));
    final b = median(pixels.map((p) => p.$3));
    final matches = pixels.where((p) => (p.$1 - r).abs() <= 12 && (p.$2 - g).abs() <= 12 && (p.$3 - b).abs() <= 12);
    return matches.length >= minAgreement ? Color.fromARGB(255, r, g, b) : const Color(0xFFFFFFFF);
  } catch (_) {
    return const Color(0xFFFFFFFF);
  } finally {
    thumbnail?.dispose();
    picture?.dispose();
    source.dispose();
  }
}
