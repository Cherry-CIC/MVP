import 'package:cherry_mvp/core/models/product.dart';
import 'listing_choice.dart';
import 'sizes.dart';

class CatalogueFilter {
  const CatalogueFilter({
    this.quality,
    this.size,
    this.minimum,
    this.maximum,
    this.charityId,
    this.designer = false,
    this.includeUnisex = false,
  });
  final String? quality;
  final String? size;
  final double? minimum;
  final double? maximum;
  final String? charityId;
  final bool designer;
  final bool includeUnisex;
  bool get active =>
      quality != null ||
      size != null ||
      minimum != null ||
      maximum != null ||
      charityId != null ||
      designer ||
      includeUnisex;

  bool matches(Product product, ListingChoice? choice) {
    final departmentName = department(product.category?.name ?? '');
    final details = product.subcategoryId == null ? const <String>[] : product.description.split('\n');
    if (choice != null) {
      if (product.categoryId != choice.parent.id && !(includeUnisex && departmentName == 'unisex')) return false;
      final path = choice.path;
      if (path == 'maternity' || choice.maternity) {
        if (!details.contains('Fit: Maternity')) return false;
      }
      final schoolShoes = path == 'school' && product.subcategoryId == 'footwear/school';
      final shortcut =
          choice.hasShortcuts &&
          (product.subcategoryId?.startsWith('${choice.branch}/') ?? false) &&
          details.any(
            (line) =>
                line.startsWith('Also find under: ') &&
                line.substring('Also find under: '.length).split(', ').contains(choice.label),
          );
      if (path != 'maternity' &&
          path.isNotEmpty &&
          !shortcut &&
          !schoolShoes &&
          product.subcategoryId != path &&
          !(product.subcategoryId?.startsWith('$path/') ?? false)) {
        return false;
      }
    }
    if (designer && departmentName != 'designer' && !details.contains('Designer: Yes')) {
      return false;
    }
    if (quality != null && product.quality.toUpperCase() != quality) return false;
    if (quality == null && choice?.clothing == true && !choice!.bundle && product.isTextiles) return false;
    if (size != null && !matchesSize(product.displaySize, size!)) return false;
    if (minimum != null && product.price < minimum!) return false;
    if (maximum != null && product.price > maximum!) return false;
    return charityId == null || product.charityId == charityId;
  }
}
