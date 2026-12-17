import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';
import '../cubit/wallet_cubit.dart';

class WalletMoyasarPaymentPage extends StatelessWidget {
  final String paymentId;
  final double amount;

  const WalletMoyasarPaymentPage({
    super.key,
    required this.paymentId,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Wallet recharge',
      metadata: {'flow': 'wallet_recharge', 'paymentId': paymentId},
    );
    final walletCubit = context.read<WalletCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text('recharge_wallet'.tr()),
        backgroundColor: AppColors.surfaceColor,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConfirmedMoyasarCheckout(
            config: paymentConfig,
            applePayTitle: 'apple_pay'.tr(),
            failureMessageKey: 'recharge_failed',
            // Same `/payments/confirm` body the wallet datasource sent, but with
            // the long confirm timeout and the outcome-unknown verdict, so a
            // slow confirm no longer reads as a failed (and re-paid) top-up.
            confirmCharge: (chargeId) async {
              try {
                payments_di.initPayments();
              } catch (_) {}
              final confirm = await payments_di.sl<ConfirmPaymentUseCase>()(
                paymentId: paymentId,
                chargeId: chargeId,
              );
              if (confirm.success) {
                await walletCubit.loadWalletWithTransactions();
              }
              return confirm;
            },
          ),
        ),
      ),
    );
  }
}
