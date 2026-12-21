import 'package:cherry_mvp/features/search/search_guidance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only whole clothing queries offer relevant categories', () {
    expect(isClothingQuery(' Clothes '), isTrue);
    expect(isClothingQuery('baby clothes'), isFalse);
    expect(isClothingCategory('Women'), isTrue);
    expect(isClothingCategory('Books'), isFalse);
  });

  test('suggests unambiguous single edits to garment names', () {
    for (final word in ['jakcet', 'jackt', 'jackket', 'jackot']) {
      expect(garmentSuggestion(word), 'jacket', reason: word);
    }
    for (final word in ['shirt', 'M', 'zzzzz', 'blue jakcet', 'jakxxxt']) {
      expect(garmentSuggestion(word), isNull, reason: word);
    }
  });
}
