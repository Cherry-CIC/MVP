import 'dart:async';

import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:flutter/foundation.dart';

enum ImpactView { total, bought, sold }

class ImpactViewModel extends ChangeNotifier {
  final IImpactRepository repository;
  StreamSubscription<String>? _orderUpdatesSubscription;

  ImpactViewModel({
    required this.repository,
    Stream<String>? orderUpdates,
  }) {
    _orderUpdatesSubscription = orderUpdates?.listen((_) => _handleOrderUpdated());
  }

  Status _status = Status.uninitialized;
  ImpactSummary? _summary;
  ImpactView _selectedView = ImpactView.total;
  int _requestId = 0;
  int _mountedSections = 0;
  bool _isDisposed = false;

  Status get status => _status;
  ImpactSummary? get summary => _summary;
  ImpactView get selectedView => _selectedView;
  bool get hasMountedSections => _mountedSections > 0;
  bool get hasOrderUpdatesSource => _orderUpdatesSubscription != null;

  ImpactBreakdown get selectedBreakdown {
    final summary = _summary;
    if (summary == null) {
      return ImpactBreakdown.empty;
    }
    return switch (_selectedView) {
      ImpactView.total => summary.total,
      ImpactView.bought => summary.bought,
      ImpactView.sold => summary.sold,
    };
  }

  void attachSection() {
    _mountedSections++;
  }

  void detachSection() {
    if (_mountedSections > 0) {
      _mountedSections--;
    }
    if (_mountedSections == 0) {
      clear(notify: false);
    }
  }

  Future<void> loadImpact() async {
    final requestId = ++_requestId;
    _status = Status.loading;
    _notifyIfActive();

    final result = await repository.fetchMyImpact();
    if (_isDisposed || requestId != _requestId) {
      return;
    }

    if (result.isSuccess && result.value != null) {
      _summary = result.value;
      _status = Status.success;
    } else {
      _summary = null;
      _status = Status.failure(result.error ?? 'Could not load your impact');
    }
    _notifyIfActive();
  }

  void selectView(ImpactView view) {
    if (view == _selectedView) {
      return;
    }
    _selectedView = view;
    _notifyIfActive();
  }

  void clear({bool notify = true}) {
    _requestId++;
    _summary = null;
    _status = Status.uninitialized;
    _selectedView = ImpactView.total;
    if (notify) {
      _notifyIfActive();
    }
  }

  void _handleOrderUpdated() {
    if (_isDisposed) {
      return;
    }
    if (_mountedSections > 0) {
      unawaited(loadImpact());
    } else if (_summary != null || _status.type != StatusType.uninitialized) {
      clear();
    }
  }

  void _notifyIfActive() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _orderUpdatesSubscription?.cancel();
    super.dispose();
  }
}
