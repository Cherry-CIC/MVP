import 'package:cherry_mvp/core/models/product.dart';
import 'package:flutter/foundation.dart';

extension PublicListingVisibility on Product {
  bool hiddenFromPublic(DeletedListings? listings) => status == 'unlisted' || listings?.hiddenFromPublic(id) == true;
}

/// Confirmed deletions remain hidden for this app session, including across
/// account changes and responses from requests started before deletion.
class DeletedListings extends ChangeNotifier {
  final Set<String> _ids = {};
  // Only public lists use this reversible filter. An owner can still open,
  // edit or delete an unlisted item, and restoring it never clears a deletion.
  final Set<String> _unlisted = {};

  bool contains(String id) => _ids.contains(id.trim());

  bool hiddenFromPublic(String id) => contains(id) || _unlisted.contains(id.trim());

  void setUnlisted(String id, bool hidden) {
    final key = id.trim();
    if (key.isEmpty || contains(key)) return;
    final changed = hidden ? _unlisted.add(key) : _unlisted.remove(key);
    if (changed) notifyListeners();
  }

  void add(String id) {
    final listingId = id.trim();
    if (listingId.isEmpty || !_ids.add(listingId)) return;
    _unlisted.remove(listingId);
    notifyListeners();
  }
}
