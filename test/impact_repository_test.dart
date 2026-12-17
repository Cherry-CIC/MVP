import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiService implements ApiService {
  final Result<dynamic> Function() _respond;
  final List<String> requestedEndpoints = [];
  final List<dynamic> patchPayloads = [];

  _FakeApiService(this._respond);

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requestedEndpoints.add(endpoint);
    final result = _respond();
    if (!result.isSuccess) {
      return Result.failure(result.error, statusCode: result.statusCode);
    }
    return Result.success(result.value as T, statusCode: result.statusCode);
  }

  @override
  Future<Result<T>> patch<T>(String endpoint, {dynamic data}) async {
    requestedEndpoints.add('PATCH $endpoint');
    patchPayloads.add(data);
    final result = _respond();
    if (!result.isSuccess) {
      return Result.failure(result.error, statusCode: result.statusCode);
    }
    return Result.success(result.value as T, statusCode: result.statusCode);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('calls /api/impact/me and returns the summary', () async {
    final api = _FakeApiService(
      () => Result.success({
        'success': true,
        'data': {
          'currency': 'GBP',
          'visibleOnProfile': true,
          'bought': {
            'total': 2500,
            'byCharity': [
              {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 2500},
            ],
          },
          'sold': {'total': 0, 'byCharity': []},
          'total': {
            'total': 2500,
            'byCharity': [
              {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 2500},
            ],
          },
        },
      }),
    );

    final result = await ImpactRepository(api).fetchMyImpact();

    expect(api.requestedEndpoints, ['/api/impact/me']);
    expect(result.isSuccess, isTrue);
    expect(result.value!.visibleOnProfile, isTrue);
    expect(result.value!.bought.totalMinor, 2500);
    expect(result.value!.bought.byCharity.first.name, 'WaterAid');
  });

  test('calls /api/impact/users/:userId for public impact summaries', () async {
    final api = _FakeApiService(
      () => Result.success({
        'success': true,
        'data': {'visibleOnProfile': false},
      }),
    );

    final result = await ImpactRepository(api).fetchUserImpact('seller-1');

    expect(api.requestedEndpoints, ['/api/impact/users/seller-1']);
    expect(result.isSuccess, isTrue);
    expect(result.value!.visibleOnProfile, isFalse);
  });

  test('patches /api/impact/me/visibility and returns saved preference', () async {
    final api = _FakeApiService(
      () => Result.success({
        'success': true,
        'data': {'visibleOnProfile': false},
      }),
    );

    final result = await ImpactRepository(api).updateMyImpactVisibility(
      visibleOnProfile: false,
    );

    expect(api.requestedEndpoints, ['PATCH /api/impact/me/visibility']);
    expect(api.patchPayloads, [
      {'visibleOnProfile': false},
    ]);
    expect(result.isSuccess, isTrue);
    expect(result.value, isFalse);
  });

  test('masks server errors when updating visibility fails', () async {
    final api = _FakeApiService(() => Result.failure('secret stack trace'));

    final result = await ImpactRepository(api).updateMyImpactVisibility(
      visibleOnProfile: false,
    );

    expect(result.isSuccess, isFalse);
    expect(result.error, AppStrings.impactVisibilityUpdateError);
  });

  test('returns a friendly error without leaking server details', () async {
    final api = _FakeApiService(() => Result.failure('secret server detail'));

    final result = await ImpactRepository(api).fetchMyImpact();

    expect(result.isSuccess, isFalse);
    expect(result.error, 'Could not load your impact');
    expect(result.error, isNot(contains('secret')));
  });

  test('fails safely when the response is the wrong shape', () async {
    final api = _FakeApiService(() => Result.success({'success': true}));

    final result = await ImpactRepository(api).fetchMyImpact();

    expect(result.isSuccess, isFalse);
    expect(result.error, 'Could not load your impact');
  });

  test('fails safely when something unexpected goes wrong', () async {
    final api = _FakeApiService(() => throw Exception('network exploded'));

    final result = await ImpactRepository(api).fetchMyImpact();

    expect(result.isSuccess, isFalse);
    expect(result.error, 'Could not load your impact');
  });
}
