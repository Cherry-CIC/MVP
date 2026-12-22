import 'dart:ui' as ui;

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/features/charity_page/widgets/charity_logo.dart';
import 'package:cherry_mvp/features/charity_page/widgets/logo_edge_colour.dart';
import 'package:cherry_mvp/features/discover/widgets/discover_charity_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bucket = 'https://firebasestorage.googleapis.com/v0/b/cherry-mvp.firebasestorage.app/o/';
  const waterAid = '${bucket}charities%2Fwater%20aid%20logo.png?alt=media';
  for (final brightness in Brightness.values) {
    testWidgets('Discover fits the badge to the logo and keeps the tap area in ${brightness.name} mode', (
      tester,
    ) async {
      for (final (path, dark) in [
        (AppImages.saveTheChildrenLogo, false),
        (AppImages.disasterAidUkIrelandLogo, false),
        (AppImages.catWelfareGroupLogo, true),
      ]) {
        final asset = AssetImage(path);
        await tester.runAsync(asset.evict);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: DiscoverCharityCard(
                title: 'Charity',
                description: '',
                imagePath: AppImages.discoverImage1,
                logoPath: path,
                logoUsesDarkBackground: dark,
                likes: 0,
              ),
            ),
          ),
        );
        final target = find.byKey(const ValueKey('discover-charity-logo-Charity'));
        final badge = find.descendant(of: target, matching: find.byType(Container));
        expect(tester.getSize(badge), const Size(72, 48), reason: 'before the first frame');
        await tester.runAsync(() => precacheImage(asset, tester.element(target)));
        await tester.pumpAndSettle();
        final image = tester.widget<RawImage>(find.descendant(of: badge, matching: find.byType(RawImage))).image!;
        final source = Size(image.width.toDouble(), image.height.toDouble());
        final fitted = applyBoxFit(BoxFit.contain, source, const Size(64, 40)).destination;
        expect(tester.getSize(target), const Size(72, 48));
        expect(tester.getBottomLeft(badge), tester.getBottomLeft(target));
        expect(tester.getSize(badge).width, closeTo(fitted.width + 8, 0.01));
        expect(tester.getSize(badge).height, closeTo(fitted.height + 8, 0.01));
        expect((tester.widget<Container>(badge).decoration as BoxDecoration).color, dark ? Colors.black : Colors.white);
      }
    });

    testWidgets('WaterAid fits both badges on its cream background in ${brightness.name} mode', (tester) async {
      final asset = AssetImage(resolveCharityLogoPath(waterAid));
      await tester.runAsync(asset.evict);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CharityLogo.product(imagePath: waterAid),
                CharityLogo.picker(imagePath: waterAid),
              ],
            ),
          ),
        ),
      );
      final logos = find.byType(CharityLogo);
      expect(tester.getSize(logos.at(0)), const Size(64, 36));
      expect(tester.getSize(logos.at(1)), const Size(80, 80));
      final badge = find.descendant(of: logos.first, matching: find.byType(Container));
      expect(tester.getSize(badge), const Size(64, 36), reason: 'before the first frame');
      await tester.runAsync(() => precacheImage(asset, tester.element(badge)));
      await tester.pumpAndSettle();
      expect(tester.getSize(badge).width, lessThan(36));
      expect(tester.getSize(badge).height, 36);
      for (final image in tester.widgetList<Image>(find.descendant(of: logos, matching: find.byType(Image)))) {
        expect(image.fit, BoxFit.contain);
        expect(image.image, const AssetImage('assets/charity_logos/water_aid.png'));
      }
      for (final box in tester.widgetList<Container>(find.descendant(of: logos, matching: find.byType(Container)))) {
        expect((box.decoration as BoxDecoration).color, const Color(0xFFF8F0E5));
      }
    });
  }

  testWidgets('a different storage object keeps its own artwork', (tester) async {
    const other = '${bucket}other%2Fwater%20aid%20logo.png';
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: CharityLogo.product(imagePath: other)),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, const NetworkImage(other));
    expect(image.fit, BoxFit.contain);
    final badge = find.descendant(of: find.byType(CharityLogo), matching: find.byType(Container));
    expect(tester.getSize(badge), const Size(64, 36), reason: 'while waiting for the network image');
  });

  test('unfamiliar artwork uses its edge colour or white', () async {
    for (final scenario in ['solid', 'near match', 'thin border', 'transparent', 'mixed']) {
      final image = await _drawLogo(scenario);
      try {
        final fill = await sampleLogoEdgeColour(image);
        expect(
          fill,
          ['solid', 'near match', 'thin border'].contains(scenario) ? _purple : Colors.white,
          reason: scenario,
        );
      } finally {
        image.dispose();
      }
    }
  });

  for (final brightness in Brightness.values) {
    for (final (scenario, expected) in [
      ('solid', _purple),
      ('transparent-white', const Color(0xFF282828)),
      ('transparent', Colors.white),
    ]) {
      testWidgets('$scenario artwork matches both badges in ${brightness.name} mode', (tester) async {
        final path = 'https://example.org/$scenario.png';
        final provider = NetworkImage(path);
        final image = (await tester.runAsync(() => _drawLogo(scenario)))!;
        final cache = PaintingBinding.instance.imageCache;
        cache.putIfAbsent(provider, () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: image))));
        addTearDown(() => cache.evict(provider));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CharityLogo.product(imagePath: path),
                  CharityLogo.picker(imagePath: path),
                ],
              ),
            ),
          ),
        );
        final badges = find.descendant(of: find.byType(CharityLogo), matching: find.byType(Container));
        // The 96 × 64 image fits at 42 × 28 inside the product badge. The picker stays fixed.
        expect(tester.getSize(badges.first), const Size(50, 36));
        expect(tester.getSize(badges.last), const Size(80, 80));
        // Raster readback completes on the engine thread, outside the fake widget clock.
        for (var i = 0; i < 100; i++) {
          if (tester.widgetList<Container>(badges).every((w) => (w.decoration as BoxDecoration).color == expected)) {
            break;
          }
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }
        expect(tester.widgetList<Container>(badges).map((w) => (w.decoration as BoxDecoration).color), [
          expected,
          expected,
        ]);
        for (final widget in tester.widgetList<Image>(find.byType(Image))) {
          expect(widget.fit, BoxFit.contain);
          expect(widget.image, provider);
        }
      });
    }
  }
}

const _purple = Color(0xFF654395);

Future<ui.Image> _drawLogo(String scenario) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (!scenario.startsWith('transparent')) {
    canvas.drawColor(_purple, BlendMode.src);
  }
  if (scenario == 'mixed' || scenario == 'near match') {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, scenario == 'mixed' ? 48 : 16, 64),
      Paint()..color = scenario == 'mixed' ? Colors.orange : const Color(0xFF674295),
    );
  }
  // The foreground dominates the area but never touches the perimeter.
  canvas.drawRect(
    const Rect.fromLTWH(6, 6, 84, 52),
    Paint()..color = scenario == 'transparent-white' ? Colors.white : Colors.black,
  );
  if (scenario == 'thin border') canvas.drawRect(const Rect.fromLTWH(1, 1, 94, 62), Paint()..color = Colors.black);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(96, 64);
  } finally {
    picture.dispose();
  }
}
