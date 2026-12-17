import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';

/// دفع طلب رحلة مدرسية بالبطاقة عبر Moyasar (يُطابق مسار شحن المحفظة و `/payments/confirm`).
class TripRequestMoyasarPaymentPage extends StatelessWidget {
  const TripRequestMoyasarPaymentPage({
    super.key,
    required this.tripRequestId,
    required this.paymentId,
    required this.amount,
  });

  final String tripRequestId;
  final String paymentId;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'School trip request',
      metadata: {
        'flow': 'trip_request',
        'tripRequestId': tripRequestId,
        'paymentId': paymentId,
      },
      samsungPayOrderNumber: paymentId,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('trip_payment_section_title'.tr()),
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
                tripRequestId: tripRequestId,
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
