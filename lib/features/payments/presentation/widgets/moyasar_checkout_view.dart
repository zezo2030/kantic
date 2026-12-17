import 'dart:io' show Platform;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:moyasar/moyasar.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/payment_entities.dart';
import '../services/samsung_pay_bridge.dart';

PaymentConfig buildMoyasarPaymentConfig({
  required double amount,
  required String description,
  required Map<String, dynamic> metadata,
  String? samsungPayOrderNumber,
}) {
  return PaymentConfig(
    publishableApiKey: ApiConstants.moyasarPublishableKey,
    amount: (amount * 100).round(),
    currency: 'SAR',
    description: description,
    metadata: metadata,
    supportedNetworks: const [
      PaymentNetwork.visa,
      PaymentNetwork.mada,
      PaymentNetwork.masterCard,
    ],
    creditCard: CreditCardConfig(
      saveCard: false,
      manual: false,
    ),
    applePay: ApplePayConfig(
      merchantId: ApiConstants.moyasarApplePayMerchantId,
      label: ApiConstants.moyasarApplePayLabel,
      saveCard: false,
      manual: false,
    ),
    samsungPay: samsungPayOrderNumber != null && isSamsungPayConfigured
        ? SamsungPayConfig(
            serviceId: ApiConstants.moyasarSamsungPayServiceId,
            merchantName: ApiConstants.moyasarSamsungPayMerchantName,
            orderNumber: samsungPayOrderNumber,
            manual: false,
          )
        : null,
  );
}

PaymentConfig buildSamsungPayPaymentConfig({
  required double amount,
  required String description,
  required Map<String, dynamic> metadata,
  required String orderNumber,
}) {
  return PaymentConfig(
    publishableApiKey: ApiConstants.moyasarPublishableKey,
    amount: (amount * 100).round(),
    currency: 'SAR',
    description: description,
    metadata: metadata,
    samsungPay: SamsungPayConfig(
      serviceId: ApiConstants.moyasarSamsungPayServiceId,
      merchantName: ApiConstants.moyasarSamsungPayMerchantName,
      orderNumber: orderNumber,
      manual: false,
    ),
  );
}

bool get isSamsungPayConfigured =>
    ApiConstants.moyasarSamsungPayServiceId.trim().isNotEmpty;

String extractMoyasarError(dynamic result, String fallbackMessage) {
  if (result is ApiError) return result.message;
  if (result is AuthError) return result.message;
  if (result is ValidationError) return result.message;
  if (result is PaymentCanceledError) return result.message;
  if (result is UnprocessableTokenError) return result.message;
  if (result is TimeoutError) return result.message;
  if (result is NetworkError) return result.message;
  if (result is UnspecifiedError) return result.message;
  return fallbackMessage;
}

/// Copy to show when `/payments/confirm` did not come back successful.
///
/// The API words the reason for the user (issuer decline, expired 3DS code,
/// purchase limit, ...), so its message wins over the app's generic line; the
/// fallback is only for a failure the server did not explain.
String confirmFailureMessage(
  ConfirmPaymentResultEntity confirm,
  String fallbackMessage,
) {
  final message = confirm.message?.trim();
  if (message == null || message.isEmpty) return fallbackMessage;
  // Internal/technical text is not worth showing; keep the generic line.
  if (message.startsWith('Confirm payment failed:')) return fallbackMessage;
  return message;
}

String normalizePaymentError(dynamic result, String fallbackMessage) {
  final raw = extractMoyasarError(result, fallbackMessage).trim();
  if (raw.startsWith('Exception: ')) {
    return raw.replaceFirst('Exception: ', '').trim();
  }
  return raw.isEmpty ? fallbackMessage : raw;
}

/// Sends a charge Moyasar reported as paid to `/payments/confirm`.
typedef ConfirmMoyasarCharge = Future<ConfirmPaymentResultEntity> Function(
  String chargeId,
);

/// Moyasar checkout that owns the step after the card is charged.
///
/// Once Moyasar reports a charge as paid, the form is gone for good: the money
/// has left the card, so offering the pay buttons again is how customers got
/// charged twice. The page then confirms that one charge (retrying when the
/// confirm never got a verdict), blocks back while it does, and if it still
/// can't confirm, offers to re-check the same charge instead of a new payment.
/// Pops `true` once the backend confirms.
class ConfirmedMoyasarCheckout extends StatefulWidget {
  const ConfirmedMoyasarCheckout({
    super.key,
    required this.config,
    required this.confirmCharge,
    this.applePayTitle,
    this.showSamsungPay = true,
    this.failureMessageKey = 'payment_failed_title',
    this.formBuilder,
    this.successResult,
  });

  final PaymentConfig config;
  final ConfirmMoyasarCharge confirmCharge;
  final String? applePayTitle;
  final bool showSamsungPay;
  final String failureMessageKey;

  /// What the page pops with once confirmed; `true` when not given.
  final Object? Function(ConfirmPaymentResultEntity confirm)? successResult;

  /// Replaces the default [MoyasarCheckoutView] form (e.g. Samsung Pay only).
  final Widget Function(
    BuildContext context,
    void Function(dynamic result) onPaymentResult,
  )? formBuilder;

  @override
  State<ConfirmedMoyasarCheckout> createState() =>
      _ConfirmedMoyasarCheckoutState();
}

class _ConfirmedMoyasarCheckoutState extends State<ConfirmedMoyasarCheckout> {
  static const _unknownOutcomeRetryDelays = [
    Duration(seconds: 3),
    Duration(seconds: 6),
  ];

  String? _chargeId;
  bool _confirming = false;
  String? _confirmError;

  void _onPaymentResult(dynamic result) {
    // A charge is already being confirmed; anything else the SDK reports
    // (a second tap, Apple Pay after the card) must not start another one.
    if (_chargeId != null) return;

    if (result is PaymentResponse) {
      final isPaid = result.status == PaymentStatus.paid ||
          result.status == PaymentStatus.authorized;
      if (isPaid) {
        setState(() => _chargeId = result.id);
        _confirm();
        return;
      }
      if (result.status == PaymentStatus.failed) {
        _showError(widget.failureMessageKey.tr());
      }
      return;
    }

    _showError(extractMoyasarError(result, widget.failureMessageKey.tr()));
  }

  Future<void> _confirm() async {
    final chargeId = _chargeId;
    if (chargeId == null || _confirming) return;
    setState(() {
      _confirming = true;
      _confirmError = null;
    });

    var confirm = await widget.confirmCharge(chargeId);
    for (final delay in _unknownOutcomeRetryDelays) {
      if (confirm.success || !confirm.outcomeUnknown || !mounted) break;
      await Future<void>.delayed(delay);
      if (!mounted) return;
      confirm = await widget.confirmCharge(chargeId);
    }

    if (!mounted) return;
    if (confirm.success) {
      Navigator.of(context).pop(widget.successResult?.call(confirm) ?? true);
      return;
    }
    setState(() {
      _confirming = false;
      _confirmError = confirmFailureMessage(
        confirm,
        'payment_charged_not_confirmed'.tr(),
      );
    });
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.errorColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_chargeId == null) {
      return widget.formBuilder?.call(context, _onPaymentResult) ??
          MoyasarCheckoutView(
            config: widget.config,
            applePayTitle: widget.applePayTitle,
            showSamsungPay: widget.showSamsungPay,
            onPaymentResult: _onPaymentResult,
          );
    }

    final theme = Theme.of(context);
    return PopScope(
      canPop: !_confirming,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_confirming) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                Text(
                  'payment_confirming'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'payment_confirming_do_not_close'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ] else ...[
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  _confirmError ?? 'payment_charged_not_confirmed'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'payment_do_not_pay_again'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _confirm,
                    child: Text('payment_recheck'.tr()),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text('close'.tr()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MoyasarCheckoutView extends StatelessWidget {
  const MoyasarCheckoutView({
    super.key,
    required this.config,
    required this.onPaymentResult,
    this.applePayTitle,
    this.showSamsungPay = true,
  });

  final PaymentConfig config;
  final void Function(dynamic result) onPaymentResult;
  final String? applePayTitle;
  final bool showSamsungPay;

  bool get _canShowApplePay => !kIsWeb && Platform.isIOS;
  bool get _canTrySamsungPay =>
      !kIsWeb &&
      Platform.isAndroid &&
      showSamsungPay &&
      isSamsungPayConfigured &&
      config.samsungPay != null;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_canTrySamsungPay)
            FutureBuilder<bool>(
              future: SamsungPayBridge.isAvailable(),
              builder: (context, snapshot) {
                final available = snapshot.data ?? false;
                if (!available) {
                  return const SizedBox.shrink();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SamsungPay(
                      config: config,
                      onPaymentResult: onPaymentResult,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'or'.tr(),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
          if (_canShowApplePay) ...[
            if (applePayTitle != null) ...[
              Text(
                applePayTitle!,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
            ],
            ApplePay(
              config: config,
              onPaymentResult: onPaymentResult,
            ),
            const SizedBox(height: 16),
            Text(
              'or'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Text(
              'credit_card'.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
          ],
          CreditCard(
            config: config,
            onPaymentResult: onPaymentResult,
            locale: context.locale.languageCode == 'ar'
                ? const Localization.ar()
                : const Localization.en(),
          ),
        ],
      ),
    );
  }
}
