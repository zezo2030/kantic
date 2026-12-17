import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../utils/api_json.dart';

/// The best auto-apply coupon the API offers for a purchase
/// (`GET /coupons/applicable`). Welcome offers are `kind == 'welcome'`.
class ApplicableCoupon {
  const ApplicableCoupon({
    required this.code,
    required this.kind,
    this.finalAmount,
    this.value,
  });

  final String code;
  final String kind;

  /// The discount as text, e.g. "20%" or "50 SAR".
  final String? value;

  /// Price after the discount; null when asked without an amount.
  final double? finalAmount;

  bool get isWelcome => kind == 'welcome';

  static ApplicableCoupon? fromJson(Map<String, dynamic> data) {
    final c = asJsonMap(data['coupon']);
    final code = c['code']?.toString();
    if (code == null || code.isEmpty) return null;
    final amount = toDouble(c['discountValue']);
    final number = amount == null || amount <= 0
        ? null
        : amount.toStringAsFixed(amount % 1 == 0 ? 0 : 2);
    return ApplicableCoupon(
      code: code,
      value: number == null
          ? null
          : c['discountType'] == 'percentage'
          ? '$number%'
          : '$number ${'SAR'.tr()}',
      kind: c['kind']?.toString() ?? 'regular',
      finalAmount: toDouble(data['finalAmount']),
    );
  }
}

class ApplicableCoupons {
  ApplicableCoupons._();

  // Many cards ask the same question: one request per key for a short while.
  // Short because eligibility changes once the user pays (no longer "new").
  static const _ttl = Duration(minutes: 2);
  static final Map<String, (DateTime, Future<ApplicableCoupon?>)> _cache = {};

  /// Call when the user signs in or out: eligibility depends on who asks.
  static void clearCache() => _cache.clear();

  static Future<ApplicableCoupon?> fetch({
    String? branchId,
    String? productType,
    String? productId,
    double? amount,
  }) {
    final query = <String, dynamic>{
      if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
      if (productType != null) 'productType': productType,
      if (productId != null && productId.isNotEmpty) 'productId': productId,
      if (amount != null) 'amount': amount,
    };
    final key = query.toString();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1) < _ttl) return hit.$2;
    final future = _load(query).catchError((_) {
      _cache.remove(key); // retry next time instead of caching a failure
      return null;
    });
    _cache[key] = (DateTime.now(), future);
    return future;
  }

  static Future<ApplicableCoupon?> _load(Map<String, dynamic> query) async {
    final res = await DioClient.instance.get(
      '${ApiConstants.baseUrl}${ApiConstants.couponApplicableEndpoint}',
      queryParameters: query,
    );
    return ApplicableCoupon.fromJson(unwrapData(res.data));
  }
}

/// Builds [builder] with the auto-apply coupon for this purchase, or null
/// while loading / when there is none.
class ApplicableCouponBuilder extends StatefulWidget {
  const ApplicableCouponBuilder({
    super.key,
    required this.builder,
    this.branchId,
    this.productType,
    this.productId,
    this.amount,
  });

  final String? branchId;
  final String? productType;
  final String? productId;
  final double? amount;
  final Widget Function(BuildContext context, ApplicableCoupon? coupon) builder;

  @override
  State<ApplicableCouponBuilder> createState() =>
      _ApplicableCouponBuilderState();
}

class _ApplicableCouponBuilderState extends State<ApplicableCouponBuilder> {
  late Future<ApplicableCoupon?> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  @override
  void didUpdateWidget(covariant ApplicableCouponBuilder old) {
    super.didUpdateWidget(old);
    if (old.branchId != widget.branchId ||
        old.productType != widget.productType ||
        old.productId != widget.productId ||
        old.amount != widget.amount) {
      _future = _fetch();
    }
  }

  Future<ApplicableCoupon?> _fetch() => ApplicableCoupons.fetch(
    branchId: widget.branchId,
    productType: widget.productType,
    productId: widget.productId,
    amount: widget.amount,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<ApplicableCoupon?>(
    future: _future,
    builder: (context, snap) => widget.builder(context, snap.data),
  );
}

/// «خصم ترحيبي» pill (or «خصم» for other auto-apply kinds).
class DiscountBadge extends StatelessWidget {
  const DiscountBadge({super.key, required this.coupon});

  final ApplicableCoupon coupon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Iconsax.discount_shape, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            [
              (coupon.isWelcome
                      ? 'welcome_discount'
                      : coupon.kind == 'reward'
                      ? 'reward_badge'
                      : 'discount_badge')
                  .tr(),
              ?coupon.value,
            ].join(' '),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge shown on a branch card when the branch has a welcome offer.
class BranchWelcomeBadge extends StatelessWidget {
  const BranchWelcomeBadge({super.key, required this.branchId});

  final String branchId;

  @override
  Widget build(BuildContext context) => ApplicableCouponBuilder(
    branchId: branchId,
    builder: (context, coupon) => coupon != null && coupon.isWelcome
        ? DiscountBadge(coupon: coupon)
        : const SizedBox.shrink(),
  );
}
