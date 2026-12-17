import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:user_app/core/storage/secure_storage_service.dart';
import 'package:user_app/core/network/dio_client.dart';
import 'package:user_app/core/widgets/coupon_field.dart';
import 'package:user_app/core/widgets/welcome_offer.dart';

/// Answers /coupons/applicable and /coupons/preview from canned JSON.
class _FakeApi implements HttpClientAdapter {
  _FakeApi({required this.applicable, required this.preview});
  final Map<String, dynamic> applicable;
  final Map<String, dynamic> preview;
  final List<RequestOptions> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    final body = options.path.contains('applicable') ? applicable : preview;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Only the campaign code is read by CouponField.
class _FakeStorage implements SecureStorageService {
  _FakeStorage(this.code);
  final String? code;

  @override
  Future<String?> getPendingCampaignCode() async => code;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _welcome = {
  'coupon': {'code': 'WELCOME20', 'kind': 'welcome'},
};

Future<_FakeApi> _pump(
  WidgetTester tester, {
  required Map<String, dynamic> applicable,
  required Map<String, dynamic> preview,
  required List<CouponResult?> results,
}) async {
  final api = _FakeApi(applicable: applicable, preview: preview);
  DioClient.reset();
  DioClient.instance.interceptors.clear(); // no token storage in tests
  DioClient.instance.httpClientAdapter = api;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CouponField(
          amount: 200,
          branchId: 'b1',
          productType: 'subscription',
          productId: 'p1',
          onChanged: results.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  setUp(ApplicableCoupons.clearCache);

  testWidgets('a welcome offer fills and applies itself', (tester) async {
    final results = <CouponResult?>[];
    final api = await _pump(
      tester,
      applicable: _welcome,
      preview: {'valid': true, 'discountAmount': 40, 'finalAmount': 160},
      results: results,
    );

    expect(results.single?.code, 'WELCOME20');
    expect(results.single?.discount, 40);
    expect(find.text('welcome_discount'), findsOneWidget);
    // The check is scoped to this product, not just the branch.
    final preview = api.calls.last.data as Map;
    expect(preview['productType'], 'subscription');
    expect(preview['productId'], 'p1');
  });

  testWidgets('an offer the server rejects is dropped without an error', (
    tester,
  ) async {
    final results = <CouponResult?>[];
    await _pump(
      tester,
      applicable: _welcome,
      preview: {'valid': false, 'reason': 'MIN_ORDER_NOT_MET'},
      results: results,
    );

    expect(results, [null]);
    expect(find.text('WELCOME20'), findsNothing);
    expect(find.text('coupon_invalid'), findsNothing);
  });

  testWidgets('no offer (e.g. a returning customer): nothing applied', (
    tester,
  ) async {
    final results = <CouponResult?>[];
    final api = await _pump(
      tester,
      applicable: {'coupon': null},
      preview: {'valid': true},
      results: results,
    );

    expect(results, isEmpty);
    expect(api.calls.where((c) => c.path.contains('preview')), isEmpty);
    expect(find.text('welcome_discount'), findsNothing);
  });

  testWidgets('without an offer, a saved campaign link code is applied', (
    tester,
  ) async {
    GetIt.instance.registerSingleton<SecureStorageService>(
      _FakeStorage('KNABCDEF'),
    );
    addTearDown(GetIt.instance.reset);
    final results = <CouponResult?>[];
    final api = await _pump(
      tester,
      applicable: {'coupon': null},
      preview: {'valid': true, 'discountAmount': 20, 'finalAmount': 180},
      results: results,
    );

    expect(results.single?.code, 'KNABCDEF');
    expect((api.calls.last.data as Map)['code'], 'KNABCDEF');
    // A typed code, not the «welcome» label.
    expect(find.text('welcome_discount'), findsNothing);
  });
}
