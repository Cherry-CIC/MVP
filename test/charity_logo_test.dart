import 'package:cherry_mvp/features/charity_page/widgets/charity_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bucket = 'https://firebasestorage.googleapis.com/v0/b/cherry-mvp.firebasestorage.app/o/';
  const waterAid = '${bucket}charities%2Fwater%20aid%20logo.png?alt=media';
  for (final brightness in Brightness.values) {
    testWidgets('WaterAid fits both badges on its cream background in ${brightness.name} mode', (tester) async {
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
  });
}
