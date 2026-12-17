import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';

/// Card payment for a private event request when the backend returns no Tap redirect URL.
class EventRequestMoyasarPaymentPage extends StatelessWidget {
  const EventRequestMoyasarPaymentPage({
    super.key,
    required this.eventRequestId,
    required this.paymentId,
    required this.amount,
  });

  final String eventRequestId;
  final String paymentId;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Private event request',
      metadata: {
        'flow': 'event_request',
        'eventRequestId': eventRequestId,
        'paymentId': paymentId,
      },
      samsungPayOrderNumber: paymentId,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('credit_card'.tr()),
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
                eventRequestId: eventRequestId,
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
