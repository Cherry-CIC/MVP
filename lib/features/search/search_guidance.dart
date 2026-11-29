const _clothingCategories = {'women', 'men', 'children', 'unisex', 'designer', 'clothing'};

bool isClothingCategory(String name) => _clothingCategories.contains(name.trim().toLowerCase());

bool isClothingQuery(String query) => const {'clothes', 'clothing'}.contains(query.trim().toLowerCase());

const _garments = {
  'jacket',
  'jumper',
  'dress',
  'jeans',
  'shirt',
  'shorts',
  'trousers',
  'skirt',
  'hoodie',
  'blouse',
  'sweater',
  'cardigan',
  'blazer',
  'leggings',
};

String? garmentSuggestion(String input) {
  final word = input.trim().toLowerCase();
  if (!RegExp(r'^[a-z]{5,}$').hasMatch(word) || _garments.contains(word)) return null;
  final matches = _garments.where((term) => _oneEditApart(word, term)).take(2).toList();
  return matches.length == 1 ? matches.first : null;
}

bool _oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  if (a.length > b.length) return _oneEditApart(b, a);
  var i = 0;
  while (i < a.length && a[i] == b[i]) {
    i++;
  }
  if (a.length < b.length) return a.substring(i) == b.substring(i + 1);
  if (i == a.length) return false;
  if (a.substring(i + 1) == b.substring(i + 1)) return true;
  return i + 1 < a.length && a[i] == b[i + 1] && a[i + 1] == b[i] && a.substring(i + 2) == b.substring(i + 2);
}
