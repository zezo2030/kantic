import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';

class SubscriptionMoyasarPaymentPage extends StatelessWidget {
  const SubscriptionMoyasarPaymentPage({
    super.key,
    required this.subscriptionPurchaseId,
    required this.paymentId,
    required this.amount,
  });

  final String subscriptionPurchaseId;
  final String paymentId;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Subscription payment',
      metadata: {
        'flow': 'subscription_purchase',
        'subscriptionPurchaseId': subscriptionPurchaseId,
        'paymentId': paymentId,
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('subscription_checkout'.tr()),
        backgroundColor: AppColors.surfaceColor,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConfirmedMoyasarCheckout(
            config: paymentConfig,
            applePayTitle: 'apple_pay'.tr(),
            confirmCharge: (chargeId) {
              try {
                payments_di.initPayments();
              } catch (_) {}
              return payments_di.sl<ConfirmPaymentUseCase>()(
                subscriptionPurchaseId: subscriptionPurchaseId,
                paymentId: paymentId,
                chargeId: chargeId,
              );
            },
          ),
        ),
      ),
    );
  }
}
