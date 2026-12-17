import 'dart:async';

import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeImpactRepository implements IImpactRepository {
  final Future<Result<ImpactSummary>> Function() _respond;
  final Future<Result<ImpactSummary>> Function(String userId)? respondUser;
  final Future<Result<bool>> Function(bool visible)? respondVisibility;

  _FakeImpactRepository(
    this._respond, {
    this.respondUser,
    this.respondVisibility,
  });

  @override
  Future<Result<ImpactSummary>> fetchMyImpact() => _respond();

  @override
  Future<Result<ImpactSummary>> fetchUserImpact(String userId) =>
      respondUser != null ? respondUser!(userId) : _respond();

  @override
  Future<Result<bool>> updateMyImpactVisibility({
    required bool visibleOnProfile,
  }) => respondVisibility != null
      ? respondVisibility!(visibleOnProfile)
      : Future.value(Result.success(visibleOnProfile));
}

const _summary = ImpactSummary(
  currency: 'GBP',
  bought: ImpactBreakdown(
    totalMinor: 2500,
    byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 2500)],
  ),
  sold: ImpactBreakdown(
    totalMinor: 1200,
    byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 1200)],
  ),
  total: ImpactBreakdown(
    totalMinor: 3700,
    byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 3700)],
  ),
);

void main() {
  test('starts empty before anything is loaded', () {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    expect(viewModel.status.type, StatusType.uninitialized);
    expect(viewModel.summary, isNull);
    expect(viewModel.selectedBreakdown.isEmpty, isTrue);
  });

  test('shows loading while waiting, then the total pie', () async {
    final answer = Completer<Result<ImpactSummary>>();
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() => answer.future),
    );

    final loading = viewModel.loadImpact();
    expect(viewModel.status.type, StatusType.loading);

    answer.complete(Result.success(_summary));
    await loading;

    expect(viewModel.status.type, StatusType.success);
    expect(viewModel.selectedView, ImpactView.total);
    expect(viewModel.selectedBreakdown.totalMinor, 3700);
  });

  test('shows the error message when loading fails', () async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.failure('Could not load your impact'),
      ),
    );

    await viewModel.loadImpact();

    expect(viewModel.status.type, StatusType.failure);
    expect(viewModel.status.message, 'Could not load your impact');
    expect(viewModel.summary, isNull);
  });

  test('switching tabs shows the right pie and redraws the screen', () async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );
    await viewModel.loadImpact();

    var redraws = 0;
    viewModel.addListener(() => redraws++);

    viewModel.selectView(ImpactView.bought);
    expect(viewModel.selectedBreakdown.totalMinor, 2500);

    viewModel.selectView(ImpactView.sold);
    expect(viewModel.selectedBreakdown.totalMinor, 1200);

    viewModel.selectView(ImpactView.sold);
    expect(redraws, 2);
  });

  test('after sign-out, a late answer is ignored', () async {
    final answer = Completer<Result<ImpactSummary>>();
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() => answer.future),
    );

    final loading = viewModel.loadImpact();
    viewModel.clear();
    answer.complete(Result.success(_summary));
    await loading;

    expect(viewModel.summary, isNull);
    expect(viewModel.status.type, StatusType.uninitialized);
  });

  test('detaching one section preserves state while another section remains mounted', () async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    viewModel.attachSection();
    viewModel.attachSection();
    await viewModel.loadImpact();

    viewModel.detachSection();
    expect(viewModel.status.type, StatusType.success);
    expect(viewModel.summary, isNotNull);

    viewModel.detachSection();
    expect(viewModel.status.type, StatusType.uninitialized);
    expect(viewModel.summary, isNull);
  });

  test('reloads automatically when an order is confirmed while mounted', () async {
    var calls = 0;
    final updatedSummary = ImpactSummary(
      currency: 'GBP',
      bought: const ImpactBreakdown(
        totalMinor: 4000,
        byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 4000)],
      ),
      sold: _summary.sold,
      total: const ImpactBreakdown(
        totalMinor: 5200,
        byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 5200)],
      ),
    );
    final orderUpdates = StreamController<String>.broadcast();
    addTearDown(orderUpdates.close);

    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async {
        calls++;
        return Result.success(calls == 1 ? _summary : updatedSummary);
      }),
      orderUpdates: orderUpdates.stream,
    );
    addTearDown(viewModel.dispose);

    viewModel.attachSection();
    await viewModel.loadImpact();
    expect(viewModel.selectedBreakdown.totalMinor, 3700);

    orderUpdates.add('order-1');
    await Future<void>.delayed(Duration.zero);

    expect(calls, 2);
    expect(viewModel.selectedBreakdown.totalMinor, 5200);
  });

  for (final loadFirst in [true, false]) {
    test('refresh overlapping a save keeps new totals and saved visibility (load first: $loadFirst)', () async {
      final load = Completer<Result<ImpactSummary>>();
      final save = Completer<Result<bool>>();
      final model = ImpactViewModel(
        repository: _FakeImpactRepository(
          () => load.future,
          respondVisibility: (_) => save.future,
        ),
      );
      addTearDown(model.dispose);

      final earlierLoad = loadFirst ? model.loadImpact() : null;
      final saving = model.setVisibleOnProfile(false);
      final refreshing = earlierLoad ?? model.loadImpact();
      save.complete(Result.success(false));
      await saving;
      load.complete(Result.success(_summary));
      await refreshing;

      expect(model.summary?.total.totalMinor, 3700);
      expect(model.summary?.visibleOnProfile, isFalse);
      expect(model.visibleOnProfile, isFalse);
    });
  }

  test('reopening settings retries a failed load without duplicating successful loads', () async {
    var calls = 0;
    final model = ImpactViewModel(
      repository: _FakeImpactRepository(() async => ++calls == 1
          ? Result.failure('Offline')
          : Result.success(_summary)),
    );
    addTearDown(model.dispose);
    await model.ensureLoaded();
    await model.ensureLoaded();
    await model.ensureLoaded();
    expect(calls, 2);
    expect(model.status.type, StatusType.success);
  });

  test('updates visibility and rolls back on failure', () async {
    var shouldFail = false;
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.success(_summary),
        respondVisibility: (visible) async => shouldFail
            ? Result.failure('Could not update your impact tracker visibility')
            : Result.success(visible),
      ),
    );

    await viewModel.loadImpact();
    expect(viewModel.visibleOnProfile, isTrue);

    final hideResult = await viewModel.setVisibleOnProfile(false);
    expect(hideResult.isSuccess, isTrue);
    expect(viewModel.visibleOnProfile, isFalse);

    shouldFail = true;
    final failedShow = await viewModel.setVisibleOnProfile(true);
    expect(failedShow.isSuccess, isFalse);
    expect(viewModel.visibleOnProfile, isFalse);
  });

  test('forUser loads impact for the requested public user ID', () async {
    String? requestedUser;
    final viewModel = ImpactViewModel.forUser(
      repository: _FakeImpactRepository(
        () async => throw StateError('fetchMyImpact should not be called'),
        respondUser: (userId) async {
          requestedUser = userId;
          return Result.success(_summary);
        },
      ),
      userId: 'seller-42',
    );

    await viewModel.loadImpact();

    expect(requestedUser, 'seller-42');
    expect(viewModel.status.type, StatusType.success);
    expect(viewModel.selectedBreakdown.totalMinor, 3700);
  });
}