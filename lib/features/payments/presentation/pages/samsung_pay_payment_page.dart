import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:moyasar/moyasar.dart' as moyasar;

import '../../../../core/theme/app_colors.dart';
import '../../di/payments_injection.dart' as payments_di;
import '../../domain/usecases/confirm_payment_usecase.dart';
import '../widgets/moyasar_checkout_view.dart';

class SamsungPayPaymentPage extends StatelessWidget {
  const SamsungPayPaymentPage({
    super.key,
    required this.paymentId,
    required this.amount,
    this.bookingId,
    this.eventRequestId,
    this.tripRequestId,
    this.walletSessionData,
  });

  final String paymentId;
  final double amount;
  final String? bookingId;
  final String? eventRequestId;
  final String? tripRequestId;
  final Map<String, dynamic>? walletSessionData;

  @override
  Widget build(BuildContext context) {
    if (!isSamsungPayConfigured) {
      return Scaffold(
        appBar: AppBar(
          title: Text('samsung_pay'.tr()),
          backgroundColor: AppColors.surfaceColor,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'samsung_pay_unavailable'.tr(),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final paymentConfig = buildSamsungPayPaymentConfig(
      amount: amount,
      description: 'Samsung Pay',
      metadata: {
        'flow': 'samsung_pay',
        'paymentId': paymentId,
        if (bookingId != null) 'bookingId': bookingId,
        if (eventRequestId != null) 'eventRequestId': eventRequestId,
        if (tripRequestId != null) 'tripRequestId': tripRequestId,
        if (walletSessionData != null && walletSessionData!.isNotEmpty)
          'walletSessionData': walletSessionData,
      },
      orderNumber: paymentId,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('samsung_pay'.tr()),
        backgroundColor: AppColors.surfaceColor,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConfirmedMoyasarCheckout(
            config: paymentConfig,
            confirmCharge: (chargeId) {
              try {
                payments_di.initPayments();
              } catch (_) {}
              return payments_di.sl<ConfirmPaymentUseCase>()(
                bookingId: bookingId,
                eventRequestId: eventRequestId,
                tripRequestId: tripRequestId,
                paymentId: paymentId,
                chargeId: chargeId,
                provider: 'moyasar',
              );
            },
            formBuilder: (context, onPaymentResult) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'samsung_pay_android_only'.tr(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                moyasar.SamsungPay(
                  config: paymentConfig,
                  onPaymentResult: onPaymentResult,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
