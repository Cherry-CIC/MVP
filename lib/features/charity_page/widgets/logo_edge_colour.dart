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
    picture = recorder.endRecording();
    thumbnail = await picture.toImage(size, size + 2);
    final bytes = await thumbnail.toByteData(format: ImageByteFormat.rawStraightRgba);
    if (bytes == null) return const Color(0xFFFFFFFF);

    final pixels = <(int, int, int)>[];
    void sample(int x, int y) {
      final offset = (y * size + x) * 4;
      if (bytes.getUint8(offset + 3) < 245) return;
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
