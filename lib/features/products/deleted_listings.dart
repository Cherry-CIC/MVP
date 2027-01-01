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
  final _visibility = <String, ({bool hidden, int revision, int changedAt})>{};
  int _revision = 0;

  bool contains(String id) => _ids.contains(id.trim());

  bool? isUnlisted(String id) => _visibility[id.trim()]?.hidden;

  bool hiddenFromPublic(String id) => contains(id) || isUnlisted(id) == true;

  // Capture before starting the request. A response can only reconcile a
  // listing if no newer visibility change has been recorded for that ID.
  int beginRead() => ++_revision;

  // A read begun before a restore can legitimately omit the hidden listing.
  bool hiddenDuringRead(String id, int? read) {
    final state = _visibility[id.trim()];
    return state != null && (state.hidden || (read != null && state.changedAt > read));
  }

  void reconcilePublic(Iterable<Product> products, int? read) {
    if (read == null || _visibility.isEmpty) return;
    for (final product in products) {
      if (product.status == 'active' && isUnlisted(product.id) != null) {
        setUnlisted(product.id, false, read: read);
      }
    }
  }

  void setUnlisted(String id, bool hidden, {int? read}) {
    final key = id.trim();
    if (key.isEmpty || contains(key)) return;
    final previous = _visibility[key];
    if (read != null && read < (previous?.revision ?? 0)) return;
    // Remember the first active result so older hidden responses cannot
    // override it. Keep changedAt at zero until visibility actually changes.
    if (read != null && previous == null && !hidden) {
      _visibility[key] = (hidden: false, revision: read, changedAt: 0);
      return;
    }
    final now = ++_revision;
    final changed = previous?.hidden != hidden;
    _visibility[key] = (hidden: hidden, revision: read ?? now, changedAt: changed ? now : previous!.changedAt);
    if (changed) notifyListeners();
  }

  void add(String id) {
    final listingId = id.trim();
    if (listingId.isEmpty || !_ids.add(listingId)) return;
    _visibility.remove(listingId);
    notifyListeners();
  }
}
