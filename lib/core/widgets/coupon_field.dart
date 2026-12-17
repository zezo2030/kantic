import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../storage/secure_storage_service.dart';
import '../utils/api_json.dart';
import 'welcome_offer.dart';

/// Result of a successfully validated coupon.
class CouponResult {
  const CouponResult({
    required this.code,
    required this.discount,
    required this.finalAmount,
  });

  final String code;
  final double discount;
  final double finalAmount;
}

/// A reusable coupon input that validates the code against the backend
/// (`POST /coupons/preview`) and reports the applied discount to the parent.
///
/// Usage: place it in any checkout page, pass the gross [amount] to discount
/// and the [branchId] (when known), then read the validated code/discount
/// from [onChanged]. The backend re-validates and re-applies on payment, so
/// this widget is purely for UX.
class CouponField extends StatefulWidget {
  const CouponField({
    super.key,
    required this.amount,
    required this.onChanged,
    this.branchId,
    this.enabled = true,
    this.productType,
    this.productId,
  });

  /// Gross amount the coupon should be evaluated against.
  final double amount;

  /// Branch the purchase belongs to (used for branch-scoped coupons).
  final String? branchId;

  /// Called with the validated coupon, or `null` when cleared/invalid.
  final ValueChanged<CouponResult?> onChanged;

  final bool enabled;

  /// `ticket|offer|subscription|event|trip`. When set, the field checks the
  /// coupon against this product and pre-fills an auto-apply (welcome) offer.
  final String? productType;
  final String? productId;

  @override
  State<CouponField> createState() => _CouponFieldState();
}

class _CouponFieldState extends State<CouponField> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  CouponResult? _applied;
  // The auto-apply offer that filled the field, shown as «خصم ترحيبي».
  ApplicableCoupon? _auto;

  @override
  void initState() {
    super.initState();
    if (widget.productType != null) _autoFill();
  }

  @override
  void didUpdateWidget(covariant CouponField old) {
    super.didUpdateWidget(old);
    // The total changed (e.g. a wizard option): re-check the applied code.
    if (old.amount != widget.amount && _applied != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _apply(silent: _auto != null);
      });
    }
  }

  Future<void> _autoFill() async {
    final offer = await ApplicableCoupons.fetch(
      branchId: widget.branchId,
      productType: widget.productType,
      productId: widget.productId,
    );
    if (!mounted || _controller.text.isNotEmpty) return;
    if (offer == null) {
      // No automatic offer: try the code from a WhatsApp campaign link.
      String? code;
      try {
        code = await GetIt.instance<SecureStorageService>()
            .getPendingCampaignCode();
      } catch (_) {}
      if (!mounted || code == null || code.isEmpty) return;
      if (_controller.text.isNotEmpty) return;
      _controller.text = code;
      await _apply(silent: true);
      return;
    }
    _controller.text = offer.code;
    _auto = offer;
    await _apply(silent: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// [silent]: an automatic try; on failure clear the field, show no error.
  Future<void> _apply({bool silent = false}) async {
    final code = _controller.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.post(
        '${ApiConstants.baseUrl}${ApiConstants.couponPreviewEndpoint}',
        data: {
          'code': code,
          'amount': widget.amount,
          if (widget.branchId != null && widget.branchId!.isNotEmpty)
            'branchId': widget.branchId,
          if (widget.productType != null) 'productType': widget.productType,
          if (widget.productId != null) 'productId': widget.productId,
        },
      );
      final data = unwrapData(res.data);
      final valid = data['valid'] == true;
      if (!mounted) return;
      if (valid) {
        final result = CouponResult(
          code: code,
          discount: toDouble(data['discountAmount']) ?? 0,
          finalAmount: toDouble(data['finalAmount']) ?? widget.amount,
        );
        setState(() {
          _applied = result;
          _loading = false;
          _error = null;
        });
        widget.onChanged(result);
      } else {
        _fail(silent);
      }
    } catch (_) {
      if (!mounted) return;
      _fail(silent);
    }
  }

  void _applyTyped() {
    FocusScope.of(context).unfocus();
    _auto = null;
    _apply();
  }

  void _fail(bool silent) {
    if (silent) {
      _controller.clear();
      _auto = null;
    }
    setState(() {
      _applied = null;
      _loading = false;
      _error = silent ? null : 'coupon_invalid'.tr();
    });
    widget.onChanged(null);
  }

  void _clear() {
    _controller.clear();
    _auto = null;
    setState(() {
      _applied = null;
      _error = null;
    });
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final applied = _applied;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.discount_shape, size: 18),
              const SizedBox(width: 8),
              Text(
                'coupon_code'.tr(),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (applied != null)
            Row(
              children: [
                const Icon(Iconsax.tick_circle, color: Colors.green, size: 20),
                const SizedBox(width: 8),
                if (_auto != null) ...[
                  DiscountBadge(coupon: _auto!),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    '${'coupon_applied'.tr()} (${applied.code})',
                    style: const TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: widget.enabled ? _clear : null,
                  child: Text('coupon_remove'.tr()),
                ),
              ],
            )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: widget.enabled && !_loading,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        hintText: 'enter_coupon'.tr(),
                        isDense: true,
                        errorText: _error,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onSubmitted: (_) => _applyTyped(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: widget.enabled && !_loading ? _applyTyped : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 0,
                      ),
                      minimumSize: const Size(76, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text('coupon_apply'.tr()),
                  ),
                ],
              ),
            ),
          if (applied != null && applied.discount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${'coupon_discount'.tr()}: -${applied.discount.toStringAsFixed(2)}',
                style: const TextStyle(color: Colors.green, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
