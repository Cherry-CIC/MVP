import 'package:cherry_mvp/features/auth/username_setup_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('username guidance follows edits and Next availability', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: UsernameSetupPage()));
    final field = find.byType(TextField);
    final button = find.byType(FilledButton);
    expect(tester.widget<TextField>(field).decoration!.helperText, contains('3 to 20'));
    for (final entry in <String, List<String>>{
      '': [],
      '   ': ['required'],
      'B!': ['at least 3', '“!”'],
      'Brad ': [],
      'Brad Venn': ['spaces'],
      'Brad.V-': ['“.”', '“-”'],
      'José🍒': ['letters A to Z'],
      'abcdefghijklmnopqrstu': ['at most 20'],
      ' Brad_Venn ': [],
    }.entries) {
      await tester.enterText(field, entry.key);
      await tester.pumpAndSettle();
      final error = tester.widget<TextField>(field).decoration!.errorText;
      expect(error == null, entry.value.isEmpty, reason: entry.key);
      for (final fragment in entry.value) {
        expect(error, contains(fragment));
      }
      expect(
        tester.widget<FilledButton>(button).onPressed != null,
        entry.key.isNotEmpty && entry.value.isEmpty,
        reason: entry.key,
      );
    }
  });
}
