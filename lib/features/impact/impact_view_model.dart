import 'dart:async';

import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:flutter/foundation.dart';

enum ImpactView { total, bought, sold }

class ImpactViewModel extends ChangeNotifier {
  final IImpactRepository repository;
  final String? targetUserId;
  StreamSubscription<String>? _orderUpdatesSubscription;

  ImpactViewModel({
    required this.repository,
    Stream<String>? orderUpdates,
  }) : targetUserId = null {
    _orderUpdatesSubscription = orderUpdates?.listen((_) => _handleOrderUpdated());
  }

  ImpactViewModel.forUser({
    required this.repository,
    required String userId,
  }) : targetUserId = userId.trim();

  Status _status = Status.uninitialized;
  ImpactSummary? _summary;
  ImpactView _selectedView = ImpactView.total;
  bool _visibleOnProfile = true;
  bool _isUpdatingVisibility = false;
  int _requestId = 0;
  int _visibilityRequestId = 0;
  int _mountedSections = 0;
  bool _isDisposed = false;

  Status get status => _status;
  ImpactSummary? get summary => _summary;
  ImpactView get selectedView => _selectedView;
  bool get visibleOnProfile => _summary?.visibleOnProfile ?? _visibleOnProfile;
  bool get isUpdatingVisibility => _isUpdatingVisibility;
  bool get hasMountedSections => _mountedSections > 0;
  bool get hasOrderUpdatesSource => _orderUpdatesSubscription != null;
  bool get isPublicUserView => targetUserId != null;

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
      clear(notify: false, resetVisibility: false);
    }
  }

  Future<void> ensureLoaded() async {
    if (_status.type == StatusType.uninitialized || _status.type == StatusType.failure) {
      await loadImpact();
    }
  }

  Future<void> loadImpact() async {
    final requestId = ++_requestId;
    final visibilityRevision = _visibilityRequestId;
    final saveInProgress = _isUpdatingVisibility;
    _status = Status.loading;
    _notifyIfActive();

    final userId = targetUserId;
    final result = userId == null
        ? await repository.fetchMyImpact()
        : await repository.fetchUserImpact(userId);
    if (_isDisposed || requestId != _requestId) {
      return;
    }

    if (result.isSuccess && result.value != null) {
      // A refresh overlapping a save may have read the old preference.
      final refreshed = result.value!;
      if (!saveInProgress && visibilityRevision == _visibilityRequestId) {
        _visibleOnProfile = refreshed.visibleOnProfile;
      }
      _summary = refreshed.copyWith(visibleOnProfile: _visibleOnProfile);
      _status = Status.success;
    } else {
      _summary = null;
      _status = Status.failure(
        result.error ??
            (isPublicUserView
                ? 'Could not load donation impact'
                : 'Could not load your impact'),
      );
    }
    _notifyIfActive();
  }

  Future<Result<bool>> setVisibleOnProfile(bool visible) async {
    if (isPublicUserView) {
      return Result.failure(AppStrings.impactVisibilityUpdateError);
    }

    final previous = visibleOnProfile;
    final visibilityRequestId = ++_visibilityRequestId;
    _visibleOnProfile = visible;
    _summary = _summary?.copyWith(visibleOnProfile: visible);
    _isUpdatingVisibility = true;
    _notifyIfActive();

    final result = await repository.updateMyImpactVisibility(
      visibleOnProfile: visible,
    );
    if (_isDisposed || visibilityRequestId != _visibilityRequestId) {
      return result;
    }

    _isUpdatingVisibility = false;
    if (result.isSuccess && result.value != null) {
      final saved = result.value!;
      _visibleOnProfile = saved;
      _summary = _summary?.copyWith(visibleOnProfile: saved);
      _notifyIfActive();
      return Result.success(saved);
    }

    _visibleOnProfile = previous;
    _summary = _summary?.copyWith(visibleOnProfile: previous);
    _notifyIfActive();
    return Result.failure(result.error ?? AppStrings.impactVisibilityUpdateError);
  }

  void selectView(ImpactView view) {
    if (view == _selectedView) {
      return;
    }
    _selectedView = view;
    _notifyIfActive();
  }

  void clear({bool notify = true, bool resetVisibility = true}) {
    _requestId++;
    _visibilityRequestId++;
    _summary = null;
    _status = Status.uninitialized;
    _selectedView = ImpactView.total;
    _isUpdatingVisibility = false;
    if (resetVisibility) {
      _visibleOnProfile = true;
    }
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
      clear(resetVisibility: false);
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
