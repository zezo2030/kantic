import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';

class GiftMoyasarPaymentPage extends StatelessWidget {
  const GiftMoyasarPaymentPage({
    super.key,
    required this.giftOrderId,
    required this.paymentId,
    required this.amount,
  });

  final String giftOrderId;
  final String paymentId;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Gift order payment',
      metadata: {
        'flow': 'gift_order',
        'giftOrderId': giftOrderId,
        'paymentId': paymentId,
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('gift_checkout_title'.tr()),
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
                giftOrderId: giftOrderId,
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
