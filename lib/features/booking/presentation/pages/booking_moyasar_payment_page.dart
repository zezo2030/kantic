import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';

/// Card payment for a booking when the backend returns no Tap redirect URL.
class BookingMoyasarPaymentPage extends StatelessWidget {
  const BookingMoyasarPaymentPage({
    super.key,
    required this.bookingId,
    required this.paymentId,
    required this.amount,
  });

  final String bookingId;
  final String paymentId;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Booking payment',
      metadata: {
        'flow': 'booking',
        'bookingId': bookingId,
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
                bookingId: bookingId,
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
