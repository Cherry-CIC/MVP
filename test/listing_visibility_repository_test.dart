import 'dart:convert';
import 'dart:typed_data';

import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

class _Auth extends Mock implements FirebaseAuth {
  @override
  User? get currentUser => null;
}

class _Adapter implements HttpClientAdapter {
  final calls = <RequestOptions>[];
  int status = 200;
  Object? response;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    return ResponseBody.fromString(
      jsonEncode(response),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late ProductRepository repository;
  const product = {'id': 'blue coat', 'userId': 'seller', 'status': 'unlisted', 'number': 1};

  setUp(() {
    adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))..httpClientAdapter = adapter;
    repository = ProductRepository(DioApiService.forTesting(_Auth(), dio: dio, safeHttpLogSink: (_) {}));
  });

  for (final hide in [true, false]) {
    test('sends one POST to the ${hide ? "unlist" : "relist"} route', () async {
      adapter.response = {
        'success': true,
        'data': {...product, 'status': hide ? 'unlisted' : 'active'},
      };
      final result = await repository.setListingHidden('blue coat', ownerId: 'seller', hidden: hide);
      expect(result.isSuccess, isTrue);
      final request = adapter.calls.single;
      expect(request.path, '/api/products/blue%20coat/${hide ? "unlist" : "relist"}');
      expect(request.method, 'POST');
      expect(request.data, isNull);
    });
  }

  test('invalid identifiers never reach the API', () async {
    for (final id in [' ', 'one/two']) {
      expect((await repository.setListingHidden(id, ownerId: 'seller', hidden: true)).isSuccess, isFalse);
    }
    expect(adapter.calls, isEmpty);
  });

  test('only a confirmed 200 for the expected listing, seller and target status counts as success', () async {
    for (final response in [
      null,
      {'success': false, 'data': product},
      {'success': true, 'data': null},
      for (final mismatch in [
        {'id': 'different'},
        {'userId': 'other'},
        {'status': 'active'},
        {'status': 'sold'},
      ])
        {
          'success': true,
          'data': {...product, ...mismatch},
        },
    ]) {
      adapter.response = response;
      final result = await repository.setListingHidden('blue coat', ownerId: 'seller', hidden: true);
      expect(result.isSuccess, isFalse, reason: '$response');
    }
    adapter.status = 202;
    adapter.response = {'success': true, 'data': product};
    expect((await repository.setListingHidden('blue coat', ownerId: 'seller', hidden: true)).isSuccess, isFalse);
  });

  for (final status in [401, 403, 404, 409, 500]) {
    test('retains HTTP $status and safe codes without retrying or leaking error details', () async {
      adapter.status = status;
      adapter.response = {'message': 'PRIVATE', 'code': status == 409 ? 'LISTING_PAYMENT_PENDING' : 'private text'};
      final result = await repository.setListingHidden('blue coat', ownerId: 'seller', hidden: false);
      expect(result.isSuccess, isFalse);
      expect(result.statusCode, status);
      expect(result.errorCode, status == 409 ? 'LISTING_PAYMENT_PENDING' : null);
      expect(result.error, isNot(contains('PRIVATE')));
      expect(adapter.calls, hasLength(1));
    });
  }
}
