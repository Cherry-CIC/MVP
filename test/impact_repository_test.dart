import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiService implements ApiService {
  final Result<dynamic> Function() _respond;
  final List<String> requestedEndpoints = [];

  _FakeApiService(this._respond);

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requestedEndpoints.add(endpoint);
    final result = _respond();
    if (!result.isSuccess) {
      return Result.failure(result.error);
    }
    return Result.success(result.value as T);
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
    expect(result.value!.bought.totalMinor, 2500);
    expect(result.value!.bought.byCharity.first.name, 'WaterAid');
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