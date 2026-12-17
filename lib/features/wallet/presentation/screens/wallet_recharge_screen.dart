import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/wallet_cubit.dart';
import '../cubit/wallet_state.dart';
import 'wallet_moyasar_payment_page.dart';
import 'wallet_recharge_success_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

class WalletRechargeScreen extends StatefulWidget {
  const WalletRechargeScreen({super.key, this.initialAmount});

  /// Pre-filled amount, e.g. from a quick-amount chip on the wallet page.
  final int? initialAmount;

  @override
  State<WalletRechargeScreen> createState() => _WalletRechargeScreenState();
}

class _WalletRechargeScreenState extends State<WalletRechargeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _amountController = TextEditingController(
    text: widget.initialAmount?.toString() ?? '',
  );

  /// Set after the first submit, so the field re-checks itself on edits.
  bool _tried = false;

  static const List<Map<String, dynamic>> _quickAmounts = [
    {'amount': 50.0, 'label': '50'},
    {'amount': 100.0, 'label': '100'},
    {'amount': 200.0, 'label': '200'},
    {'amount': 500.0, 'label': '500'},
  ];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  /// Applies one keypad press to the amount: digits, a single decimal
  /// point with up to two decimals, or backspace ('<').
  void _press(String key) {
    HapticFeedback.selectionClick();
    var t = _amountController.text;
    if (key == '<') {
      if (t.isNotEmpty) t = t.substring(0, t.length - 1);
    } else if (key == '.') {
      if (t.contains('.')) return;
      t = t.isEmpty ? '0.' : '$t.';
    } else {
      final dot = t.indexOf('.');
      if (dot != -1 && t.length - dot > 2) return;
      if (dot == -1 && t.replaceAll('.', '').length >= 6) return;
      t = t == '0' ? key : '$t$key';
    }
    setState(() => _amountController.text = t);
    if (_tried) _formKey.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WalletCubit, WalletState>(
      listener: (context, state) {
        if (state is WalletRechargeSuccess) {
          final paymentId = state.paymentId;
          final amount = state.amount;

          if (paymentId != null && paymentId.isNotEmpty && amount != null) {
            _openMoyasarCheckout(context, paymentId: paymentId, amount: amount);
          } else if (state.redirectUrl != null &&
              state.redirectUrl!.isNotEmpty) {
            _openPaymentUrl(context, state.redirectUrl!);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('payment_data_not_found'.tr()),
                backgroundColor: AppColors.errorColor,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          }
        } else if (state is WalletRechargeFailed) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.error),
              backgroundColor: AppColors.errorColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state is WalletRechargeLoading;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Scaffold(
            backgroundColor: _cream,
            body: SafeArea(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    const _TopBar(),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildDisplay(),
                            const SizedBox(height: 18),
                            _buildQuickAmounts(),
                            const SizedBox(height: 18),
                            _Keypad(onKey: isLoading ? null : _press),
                          ],
                        ),
                      ),
                    ),
                    _buildRechargeButton(context, isLoading),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The amount as a big calculator-like display. The field is read-only
  /// (the keypad below types into it) but still runs the form validator.
  Widget _buildDisplay() {
    final empty = _amountController.text.isEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _peach, width: 2),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.1),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text('💰', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'enter_amount'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'sar'.tr(),
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: _ember.last,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _amountController,
            readOnly: true,
            showCursor: false,
            enableInteractiveSelection: false,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 54,
              fontWeight: FontWeight.w900,
              color: empty ? _peach : _ink,
              height: 1.2,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              hintStyle: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 54,
                fontWeight: FontWeight.w900,
                color: _peach,
                height: 1.2,
              ),
              border: InputBorder.none,
              errorStyle: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.redAccent,
              ),
              contentPadding: EdgeInsets.zero,
            ),
            validator: (value) {
              final v = value?.trim() ?? '';
              final n = double.tryParse(v);
              if (n == null || n <= 0) return 'enter_valid_amount'.tr();
              if (n < 10) return 'minimum_recharge_amount'.tr();
              return null;
            },
          ),
          const SizedBox(height: 6),
          Text(
            'recharge_wallet_desc'.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _brown.withValues(alpha: 0.85),
              height: 1.5,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1);
  }

  /// Quick amounts as round gold coins that pop when picked.
  Widget _buildQuickAmounts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
          child: Text(
            'quick_amounts'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < _quickAmounts.length; i++)
              _Coin(
                    label: _quickAmounts[i]['label'] as String,
                    selected:
                        _amountController.text == _quickAmounts[i]['label'],
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _amountController.text =
                            _quickAmounts[i]['label'] as String;
                      });
                      if (_tried) _formKey.currentState?.validate();
                    },
                  )
                  .animate()
                  .fadeIn(delay: (80 * i).ms, duration: 250.ms)
                  .scale(
                    begin: const Offset(0.6, 0.6),
                    end: const Offset(1, 1),
                    delay: (80 * i).ms,
                    curve: Curves.easeOutBack,
                  ),
          ],
        ),
      ],
    );
  }

  Widget _buildRechargeButton(BuildContext context, bool isLoading) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(color: _cream),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: isLoading ? null : () => _onRechargePressed(context),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isLoading ? 0.7 : 1,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.3),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isLoading)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    else
                      const Icon(
                        Iconsax.wallet_add_1,
                        color: Colors.white,
                        size: 22,
                      ),
                    const SizedBox(width: 10),
                    Text(
                      isLoading ? 'loading'.tr() : 'recharge_now'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Iconsax.shield_tick, size: 15, color: _green),
              const SizedBox(width: 6),
              Text(
                'secure_payment_note'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _brown,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onRechargePressed(BuildContext context) {
    _tried = true;
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountController.text.trim());
    context.read<WalletCubit>().rechargeWallet(amount: amount);
  }

  Future<void> _openMoyasarCheckout(
    BuildContext context, {
    required String paymentId,
    required double amount,
  }) async {
    final walletCubit = context.read<WalletCubit>();
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: walletCubit,
          child: WalletMoyasarPaymentPage(paymentId: paymentId, amount: amount),
        ),
      ),
    );

    if (!mounted || confirmed == null) return;
    if (confirmed) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => WalletRechargeSuccessPage(paymentId: paymentId),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('recharge_failed'.tr()),
        backgroundColor: AppColors.errorColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openPaymentUrl(BuildContext context, String url) async {
    try {
      String urlToLaunch = url.trim();
      if (!urlToLaunch.startsWith('http://') &&
          !urlToLaunch.startsWith('https://')) {
        urlToLaunch = 'https://$urlToLaunch';
      }
      final uri = Uri.parse(urlToLaunch);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('payment_opened_in_browser'.tr()),
              backgroundColor: AppColors.infoColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
          Navigator.of(context).pop();
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('cannot_open_payment_link'.tr()),
              backgroundColor: AppColors.errorColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('error_opening_payment'.tr()),
            backgroundColor: AppColors.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _ink,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'recharge_wallet'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

/// One quick amount drawn as a gold coin with a ridged rim.
class _Coin extends StatelessWidget {
  const _Coin({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.12 : 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected ? _ember : const [Color(0xFFFFD873), _sun],
            ),
            border: Border.all(
              color: selected ? Colors.white : const Color(0xFFE8A21C),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: (selected ? _ember.last : const Color(0xFFE8A21C))
                    .withValues(alpha: 0.35),
                blurRadius: selected ? 16 : 8,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Container(
            margin: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: selected ? Colors.white : _ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft rounded number pad. Always laid out left-to-right like a phone pad.
class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});

  final ValueChanged<String>? onKey;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', '<'],
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  for (var i = 0; i < row.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _Key(value: row[i], onKey: onKey),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms, duration: 300.ms).slideY(begin: 0.08);
  }
}

class _Key extends StatefulWidget {
  const _Key({required this.value, required this.onKey});

  final String value;
  final ValueChanged<String>? onKey;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final back = widget.value == '<';
    final enabled = widget.onKey != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: enabled ? () => widget.onKey!(widget.value) : null,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: back ? _peach : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: _down ? 0.04 : 0.1),
                blurRadius: _down ? 2 : 6,
                offset: Offset(0, _down ? 1 : 3),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: back
              ? Icon(Icons.backspace_rounded, size: 20, color: _ember.last)
              : Text(
                  widget.value,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
        ),
      ),
    );
  }
}
