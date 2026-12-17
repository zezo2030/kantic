import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/coupon_field.dart';
import '../../../../core/widgets/reward_offer.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/di/auth_injection.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../data/models/subscription_plan_model.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../cubit/subscription_purchase_cubit.dart';
import '../widgets/plan_thumb.dart';
import 'my_subscriptions_page.dart';
import 'subscription_details_page.dart';
import 'subscription_moyasar_payment_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);
const _red = Color(0xFFD93025);

TextStyle _t(
  double size,
  FontWeight weight, {
  Color color = _ink,
  double? height,
}) => TextStyle(
  fontFamily: 'MontserratArabic',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

class SubscriptionCheckoutPage extends StatefulWidget {
  final SubscriptionPlanModel plan;

  const SubscriptionCheckoutPage({super.key, required this.plan});

  @override
  State<SubscriptionCheckoutPage> createState() =>
      _SubscriptionCheckoutPageState();
}

class _SubscriptionCheckoutPageState extends State<SubscriptionCheckoutPage> {
  bool _accepted = false;
  bool _isQuoteLoading = true;
  bool _isSubmitting = false;
  bool _hasActiveSubscriptionConflict = false;
  Map<String, dynamic>? _quote;
  String? _quoteErrorMessage;
  String? _latestCreatedPurchaseId;
  String? _couponCode;
  String _selectedPaymentMethod = 'credit_card';
  final TextEditingController _holderNameController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  Uint8List? _holderPhotoBytes;
  String? _holderImageUrl;
  String? _holderPhotoError;
  bool _isUploadingHolderPhoto = false;
  bool _showValidationErrors = false;

  @override
  void dispose() {
    _holderNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<SubscriptionPurchaseCubit>()..fetchQuote(widget.plan.id),
        ),
        BlocProvider.value(value: payments_di.sl<PaymentCubit>()),
      ],
      child: Builder(
        builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Scaffold(
            backgroundColor: _cream,
            body: MultiBlocListener(
              listeners: [
                BlocListener<PaymentCubit, PaymentState>(
                  listener: (context, state) async {
                    if (state is PaymentSuccess) {
                      // Ignore if another page (e.g. PaymentSuccessPage pushed
                      // via deep link) is currently on top of us; otherwise we
                      // would yank the success screen away.
                      if (ModalRoute.of(context)?.isCurrent != true) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MySubscriptionsPage(),
                        ),
                        (route) => route.isFirst,
                      );
                    } else if (state is PaymentIntentCreated) {
                      if (_selectedPaymentMethod == 'wallet') {
                        return;
                      }

                      final redirect = state.intent.redirectUrl;
                      if (redirect != null && redirect.isNotEmpty) {
                        return;
                      }

                      final purchaseId = _latestCreatedPurchaseId;
                      if (purchaseId == null || purchaseId.isEmpty) {
                        return;
                      }

                      final paid = await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder: (_) => SubscriptionMoyasarPaymentPage(
                            subscriptionPurchaseId: purchaseId,
                            paymentId: state.intent.paymentId,
                            amount: payableAmount(state.intent.amount),
                          ),
                        ),
                      );

                      if (!context.mounted) return;
                      if (paid == true) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MySubscriptionsPage(),
                          ),
                          (route) => route.isFirst,
                        );
                      }
                    } else if (state is PaymentFailure) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(state.message)));
                    }
                  },
                ),
                BlocListener<
                  SubscriptionPurchaseCubit,
                  SubscriptionPurchaseState
                >(
                  listener: (context, state) {
                    if (state is SubscriptionPurchaseQuoteReady) {
                      setState(() {
                        _quote = state.quote;
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _hasActiveSubscriptionConflict = false;
                        _quoteErrorMessage = null;
                        _showValidationErrors = false;
                      });
                    }

                    if (state is SubscriptionPurchaseLoading &&
                        _quote != null) {
                      setState(() => _isSubmitting = true);
                    }

                    if (state is SubscriptionPurchaseAlreadyActive) {
                      setState(() {
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _hasActiveSubscriptionConflict = true;
                        // The conflict screen explains it; the server text is English.
                        _quoteErrorMessage = null;
                      });
                    }

                    if (state is SubscriptionPurchaseCreated) {
                      setState(() => _isSubmitting = false);
                      final result = state.result;
                      final paymentRequired = result['paymentRequired'] == true;
                      final purchaseId = result['id']?.toString() ?? '';
                      _latestCreatedPurchaseId = purchaseId;

                      if (!paymentRequired && purchaseId.isNotEmpty) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                SubscriptionDetailsPage(purchaseId: purchaseId),
                          ),
                        );
                        return;
                      }

                      if (paymentRequired && purchaseId.isNotEmpty) {
                        _showPaymentMethodSheet(context, purchaseId);
                      }
                    }

                    if (state is SubscriptionPurchaseError) {
                      setState(() {
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _quoteErrorMessage = state.message;
                      });
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(state.message)));
                    }
                  },
                ),
              ],
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _buildTopBar(context),
                    Expanded(child: _buildStage(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStage(BuildContext context) {
    if (_isQuoteLoading) return _buildLoadingState();
    if (_hasActiveSubscriptionConflict) {
      return _buildActiveSubscriptionState(context);
    }
    if (_quote == null) return _buildQuoteErrorState(context);

    final hasName = _holderNameController.text.trim().isNotEmpty;
    final hasPhoto = _holderImageUrl?.isNotEmpty ?? false;
    // Plan and bill are review steps; the holder and consent need the user.
    final done = [true, hasName && hasPhoto, true, _accepted];

    return Stack(
      children: [
        Column(
          children: [
            _Caterpillar(done: done),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStep(
                      number: 1,
                      title: 'subscription_plan_summary'.tr(),
                      subtitle: 'subscription_plan_summary_hint'.tr(),
                      done: done[0],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPlanCard(context),
                          if (_loyaltyQuoteMap != null) ...[
                            const SizedBox(height: 12),
                            _buildSubscriptionLoyaltyCard(context),
                          ],
                        ],
                      ),
                    ),
                    _buildStep(
                      number: 2,
                      title: 'subscription_step_holder_title'.tr(),
                      done: done[1],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHolderNameCard(context),
                          const SizedBox(height: 12),
                          _buildHolderPhotoCard(context),
                        ],
                      ),
                    ),
                    _buildStep(
                      number: 3,
                      title: 'billing_details'.tr(),
                      subtitle: 'subscription_billing_hint'.tr(),
                      done: done[2],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildCouponCard(context),
                          const SizedBox(height: 12),
                          RewardChoiceCard(
                            branchId: widget.plan.branchId,
                            productType: 'subscription',
                            productId: widget.plan.id,
                            quantity: 1,
                            amount: widget.plan.price,
                            enabled: !_isSubmitting,
                          ),
                          const SizedBox(height: 12),
                          _buildBillingCard(context),
                          const SizedBox(height: 12),
                          _buildPaymentNoteCard(context),
                        ],
                      ),
                    ),
                    _buildStep(
                      number: 4,
                      title: 'terms_and_conditions'.tr(),
                      subtitle: 'subscription_terms_hint'.tr(),
                      done: done[3],
                      last: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTermsCard(context),
                          const SizedBox(height: 12),
                          _buildAcceptanceCard(context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildBottomActionBar(context),
          ],
        ),
        if (_isSubmitting)
          Positioned.fill(
            child: ColoredBox(
              color: _ink.withValues(alpha: 0.22),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: CircularProgressIndicator(color: _ember.last),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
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
              'subscription_checkout'.tr(),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(20, FontWeight.w900),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  /// One stop on the checkout path: a numbered bubble on a dashed rail with
  /// its content to the side.
  Widget _buildStep({
    required int number,
    required String title,
    String? subtitle,
    required bool done,
    required Widget child,
    bool last = false,
  }) {
    return Stack(
      children: [
        if (!last)
          PositionedDirectional(
            top: 44,
            bottom: 4,
            start: 19,
            child: CustomPaint(
              size: const Size(2, double.infinity),
              painter: _DashPainter(
                color: done ? _ember.first.withValues(alpha: 0.55) : _peach,
              ),
            ),
          ),
        PositionedDirectional(
          top: 0,
          start: 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
              child: child,
            ),
            child: Container(
              key: ValueKey(done),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _ember,
                      )
                    : null,
                color: done ? null : Colors.white,
                border: Border.all(
                  color: done ? Colors.white : _peach,
                  width: done ? 3 : 2,
                ),
                boxShadow: done
                    ? [
                        BoxShadow(
                          color: _ember.last.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : Text('$number', style: _t(15, FontWeight.w900)),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional.only(start: 52, bottom: last ? 0 : 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Text(title, style: _t(17, FontWeight.w900, height: 1.3)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: _t(12, FontWeight.w600, color: _brown, height: 1.5),
                ),
              ],
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ],
    ).animate().fadeIn(delay: (number * 80).ms, duration: 300.ms);
  }

  Widget _whiteCard({required Widget child, Color? border}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border ?? _peach, width: 1.5),
      ),
      child: child,
    );
  }

  Widget _miniTitle(String emoji, String title, [String? subtitle]) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: _t(15, FontWeight.w900))),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: _t(12, FontWeight.w600, color: _brown, height: 1.5),
          ),
        ],
      ],
    );
  }

  Widget _chip(String emoji, String label, {Color fill = _cream}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _peach, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(12, FontWeight.w800, color: _brown),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(BuildContext context) {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlanThumb(
                imageUrl: widget.plan.imageUrl,
                size: 64,
                icon: Iconsax.card,
                iconColor: _ember.first,
                background: _cream,
                borderRadius: BorderRadius.circular(16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.plan.title,
                      style: _t(20, FontWeight.w900, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'subscription_checkout_subtitle'.tr(),
                      style: _t(12, FontWeight.w600, color: _brown, height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip('👑', 'subscription_checkout_ready'.tr()),
              _chip('⚡', _usageModeLabel(widget.plan.usageMode)),
              if (widget.plan.isGiftable)
                _chip('🎁', 'subscription_giftable'.tr()),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoTile(
            context,
            emoji: '⏳',
            title: 'subscriptions_total_hours'.tr(),
            value: widget.plan.totalHours != null
                ? _formatHours(widget.plan.totalHours!)
                : 'subscription_not_specified'.tr(),
          ),
          _buildInfoTile(
            context,
            emoji: '☀️',
            title: 'subscriptions_daily_limit'.tr(),
            value: widget.plan.dailyHoursLimit != null
                ? _formatHours(widget.plan.dailyHoursLimit!)
                : 'subscription_unlimited'.tr(),
          ),
          _buildInfoTile(
            context,
            emoji: '📅',
            title: 'duration'.tr(),
            value: _durationLabel(),
            isLast: true,
          ),
          if (widget.plan.mealItems.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'subscription_meals_included'.tr(),
              style: _t(13, FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.plan.mealItems
                  .map((item) => _chip('🍽️', item, fill: Colors.white))
                  .toList(),
            ),
          ],
          if ((widget.plan.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cream,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                widget.plan.description!.trim(),
                style: _t(13, FontWeight.w500, color: _brown, height: 1.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Map<String, dynamic>? get _loyaltyQuoteMap {
    final raw = _quote?['loyalty'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  int _loyaltyQuoteInt(String key, {int fallback = 0}) {
    final map = _loyaltyQuoteMap;
    if (map == null) return fallback;
    final v = map[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? fallback;
  }

  bool _loyaltyQuoteEligible() {
    final v = _loyaltyQuoteMap?['isEligibleForFreePurchase'];
    if (v is bool) return v;
    if (v is String) return v.toLowerCase() == 'true';
    return v == 1;
  }

  Widget _buildSubscriptionLoyaltyCard(BuildContext context) {
    final completed = _loyaltyQuoteInt('completedPaidPurchases');
    final remaining = _loyaltyQuoteInt('purchasesUntilNextFree');
    final eligible = _loyaltyQuoteEligible();

    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTitle(
            '⭐',
            'subscription_loyalty_title'.tr(),
            'subscription_loyalty_subtitle'.tr(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildLoyaltyStatTile(
                  context,
                  label: 'subscription_loyalty_completed'.tr(),
                  value: '$completed',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildLoyaltyStatTile(
                  context,
                  label: 'subscription_loyalty_remaining'.tr(),
                  value: '$remaining',
                ),
              ),
            ],
          ),
          if (eligible) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _green.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Text('🎉', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'subscription_loyalty_free_this_round'.tr(),
                      style: _t(13, FontWeight.w800, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoyaltyStatTile(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: _t(11, FontWeight.w700, color: _brown, height: 1.35),
          ),
          const SizedBox(height: 4),
          Text(value, style: _t(22, FontWeight.w900, color: _ember.last)),
        ],
      ),
    );
  }

  Widget _buildCouponCard(BuildContext blocContext) {
    return CouponField(
      amount: widget.plan.price,
      branchId: widget.plan.branchId,
      productType: 'subscription',
      productId: widget.plan.id,
      enabled: !_isSubmitting,
      onChanged: (result) {
        setState(() => _couponCode = result?.code);
        blocContext.read<SubscriptionPurchaseCubit>().fetchQuote(
          widget.plan.id,
          couponCode: _couponCode,
        );
      },
    );
  }

  Widget _buildBillingCard(BuildContext context) {
    final base = _readAmount(_quote, [
      'basePrice',
      'subtotal',
      'subTotal',
      'price',
    ], fallback: widget.plan.price);
    final discount = _readAmount(_quote, [
      'discount',
      'discountAmount',
      'couponDiscount',
    ]);
    final tax = _readAmount(_quote, ['tax', 'vat', 'taxAmount', 'vatAmount']);
    final fees = _readAmount(_quote, [
      'fees',
      'serviceFee',
      'serviceFees',
      'processingFee',
    ]);

    return _whiteCard(
      child: Column(
        children: [
          _buildAmountRow(
            context,
            label: 'subscription_base_price'.tr(),
            value: _formatCurrency(base, _currency),
          ),
          if (discount > 0)
            _buildAmountRow(
              context,
              label: 'subscription_discount'.tr(),
              value: '- ${_formatCurrency(discount, _currency)}',
              valueColor: _green,
            ),
          if (tax > 0)
            _buildAmountRow(
              context,
              label: 'subscription_tax'.tr(),
              value: _formatCurrency(tax, _currency),
            ),
          if (fees > 0)
            _buildAmountRow(
              context,
              label: 'subscription_fees'.tr(),
              value: _formatCurrency(fees, _currency),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: CustomPaint(
              size: const Size(double.infinity, 2),
              painter: _DashPainter(color: _peach, horizontal: true),
            ),
          ),
          _buildAmountRow(
            context,
            label: 'subscription_due_today'.tr(),
            value: _formatCurrency(_quoteTotal, _currency),
            emphasize: true,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentNoteCard(BuildContext context) {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTitle(
            '🔐',
            'payment_notes'.tr(),
            'subscription_payment_note'.tr(),
          ),
          const SizedBox(height: 12),
          _buildInfoTile(
            context,
            emoji: '💳',
            title: 'payment_method'.tr(),
            value: 'visa_mastercard'.tr(),
          ),
          _buildInfoTile(
            context,
            emoji: '🛡️',
            title: 'secure_payment_note'.tr(),
            value: 'subscription_activation_after_payment'.tr(),
          ),
          _buildInfoTile(
            context,
            emoji: '🧾',
            title: 'subscription_checkout_followup'.tr(),
            value: 'subscription_checkout_followup_desc'.tr(),
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildHolderPhotoCard(BuildContext context) {
    final hasPhoto = _holderPhotoBytes != null;
    final busy = _isSubmitting || _isUploadingHolderPhoto;

    return _whiteCard(
      border: _holderPhotoError != null ? _red : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTitle(
            '📸',
            'subscription_holder_photo_title'.tr(),
            'subscription_holder_photo_subtitle'.tr(),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 220,
              child: hasPhoto
                  ? Image.memory(_holderPhotoBytes!, fit: BoxFit.cover)
                  : CustomPaint(
                      painter: _DashedFramePainter(color: _peach),
                      child: Container(
                        color: _cream,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🤳', style: TextStyle(fontSize: 46))
                                .animate(onPlay: (c) => c.repeat(reverse: true))
                                .moveY(begin: 0, end: -5, duration: 900.ms),
                            const SizedBox(height: 10),
                            Text(
                              'subscription_holder_photo_hint'.tr(),
                              textAlign: TextAlign.center,
                              style: _t(
                                13,
                                FontWeight.w600,
                                color: _brown,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _pillButton(
                              emoji: '🖼️',
                              label: 'subscription_holder_photo_pick_gallery'
                                  .tr(),
                              onTap: busy
                                  ? null
                                  : () => _showHolderPhotoSourceSheet(context),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          if (_isUploadingHolderPhoto) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                minHeight: 6,
                color: _ember.first,
                backgroundColor: _peach,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'subscription_holder_photo_uploading'.tr(),
              style: _t(12, FontWeight.w600, color: _brown),
            ),
          ],
          if (hasPhoto) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pillButton(
                  emoji: '🔄',
                  label: 'subscription_holder_photo_change'.tr(),
                  onTap: busy
                      ? null
                      : () => _showHolderPhotoSourceSheet(context),
                ),
                _pillButton(
                  emoji: '🗑️',
                  label: 'subscription_holder_photo_remove'.tr(),
                  onTap: busy ? null : _removeHolderPhoto,
                  filled: false,
                ),
              ],
            ),
          ],
          if (_holderPhotoError != null) ...[
            const SizedBox(height: 10),
            Text(
              _holderPhotoError!,
              style: _t(12, FontWeight.w700, color: _red),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pillButton({
    required String emoji,
    required String label,
    required VoidCallback? onTap,
    bool filled = true,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap();
            },
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.5,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: filled ? const LinearGradient(colors: _ember) : null,
            color: filled ? null : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: filled ? null : Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _t(
                    13,
                    FontWeight.w800,
                    color: filled ? Colors.white : _ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHolderNameCard(BuildContext context) {
    final hasName = _holderNameController.text.trim().isNotEmpty;

    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c, width: 1.5),
    );

    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTitle(
            '✏️',
            'subscription_child_name_title'.tr(),
            'subscription_child_name_subtitle'.tr(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _holderNameController,
            enabled: !_isSubmitting,
            textInputAction: TextInputAction.next,
            style: _t(15, FontWeight.w800),
            cursorColor: _ember.last,
            decoration: InputDecoration(
              hintText: 'subscription_child_name_hint'.tr(),
              hintStyle: _t(14, FontWeight.w500, color: _brown),
              prefixIcon: const Icon(Icons.face_rounded, color: _brown),
              errorText: _showValidationErrors && !hasName
                  ? 'subscription_child_name_required'.tr()
                  : null,
              errorStyle: _t(12, FontWeight.w700, color: _red),
              filled: true,
              fillColor: _cream,
              border: border(_peach),
              enabledBorder: border(_peach),
              disabledBorder: border(_peach),
              focusedBorder: border(_ember.first),
              errorBorder: border(_red),
              focusedErrorBorder: border(_red),
            ),
            onChanged: (_) => setState(() => _showValidationErrors = false),
          ),
        ],
      ),
    );
  }

  Widget _buildTermsCard(BuildContext context) {
    final terms = widget.plan.termsAndConditions?.trim();

    return _whiteCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('📜', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              terms == null || terms.isEmpty
                  ? 'subscription_terms_unavailable'.tr()
                  : terms,
              style: _t(13, FontWeight.w500, color: _brown, height: 1.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcceptanceCard(BuildContext context) {
    return GestureDetector(
      onTap: _isSubmitting
          ? null
          : () {
              HapticFeedback.selectionClick();
              setState(() => _accepted = !_accepted);
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _accepted ? const Color(0xFFFFF0E0) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _accepted
                ? _ember.first
                : (_showValidationErrors ? _red : _peach),
            width: 1.8,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                gradient: _accepted
                    ? const LinearGradient(colors: _ember)
                    : null,
                color: _accepted ? null : _cream,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: _accepted ? Colors.white : _peach,
                  width: 2,
                ),
              ),
              child: _accepted
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    ).animate().scale(
                      begin: const Offset(0, 0),
                      end: const Offset(1, 1),
                      duration: 400.ms,
                      curve: Curves.elasticOut,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'accept_terms_subscription'.tr(),
                    style: _t(14, FontWeight.w800, height: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'subscription_acceptance_note'.tr(),
                    style: _t(12, FontWeight.w600, color: _brown, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Sticky summary sheet: what is due today and the pay button.
  Widget _buildBottomActionBar(BuildContext context) {
    final holderName = _holderNameController.text.trim();
    final hasPhoto = _holderImageUrl?.isNotEmpty ?? false;
    final canAttemptSubmit = !_isSubmitting && !_isUploadingHolderPhoto;
    final canSubmit = _accepted && holderName.isNotEmpty && hasPhoto;

    final problems = <String>[
      if (_showValidationErrors && !hasPhoto && !_isUploadingHolderPhoto)
        'subscription_holder_photo_required'.tr(),
      if (_showValidationErrors && !_accepted)
        'subscription_terms_required'.tr(),
      if (_showValidationErrors && holderName.isEmpty)
        'subscription_child_name_required'.tr(),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'subscription_due_today'.tr(),
                          style: _t(12, FontWeight.w700, color: _brown),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: ShaderMask(
                            shaderCallback: (r) => const LinearGradient(
                              colors: _ember,
                            ).createShader(r),
                            child: Text(
                              _formatCurrency(_quoteTotal, _currency),
                              style: _t(
                                24,
                                FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: GestureDetector(
                      onTap: !canAttemptSubmit
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              if (!canSubmit) {
                                setState(() => _showValidationErrors = true);
                                return;
                              }
                              context
                                  .read<SubscriptionPurchaseCubit>()
                                  .submitPurchase(
                                    planId: widget.plan.id,
                                    acceptedTerms: true,
                                    holderName: holderName,
                                    holderImageUrl: _holderImageUrl!,
                                    couponCode: _couponCode,
                                  );
                            },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: canAttemptSubmit
                              ? LinearGradient(
                                  colors: canSubmit
                                      ? _ember
                                      : [
                                          _ember.first.withValues(alpha: 0.75),
                                          _ember.last.withValues(alpha: 0.75),
                                        ],
                                )
                              : null,
                          color: canAttemptSubmit ? null : _peach,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: canSubmit && canAttemptSubmit
                              ? [
                                  BoxShadow(
                                    color: _ember.last.withValues(alpha: 0.3),
                                    blurRadius: 16,
                                    offset: const Offset(0, 8),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('💳', style: TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'pay_continue'.tr(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _t(
                                  15,
                                  FontWeight.w900,
                                  color: canAttemptSubmit
                                      ? Colors.white
                                      : _brown,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (problems.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in problems)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '⚠️ $p',
                          style: _t(11, FontWeight.w800, color: _red),
                        ),
                      ).animate().shakeX(hz: 4, amount: 3, duration: 350.ms),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🐛', style: TextStyle(fontSize: 54))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveX(begin: -14, end: 14, duration: 900.ms)
              .then()
              .shake(hz: 2, duration: 300.ms),
          const SizedBox(height: 16),
          SizedBox(
            width: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                minHeight: 6,
                color: _ember.first,
                backgroundColor: _peach,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuoteErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _peach, width: 2),
              ),
              child: const Text('🙈', style: TextStyle(fontSize: 46)),
            ).animate().scale(
              begin: const Offset(0.6, 0.6),
              end: const Offset(1, 1),
              duration: 500.ms,
              curve: Curves.easeOutBack,
            ),
            const SizedBox(height: 18),
            Text(
              _quoteErrorMessage?.trim().isNotEmpty == true
                  ? _quoteErrorMessage!
                  : 'payment_info_not_found'.tr(),
              textAlign: TextAlign.center,
              style: _t(15, FontWeight.w800, height: 1.5),
            ),
            const SizedBox(height: 22),
            _emberButton(
              icon: Icons.refresh_rounded,
              label: 'retry'.tr(),
              onTap: () => _retryQuote(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emberButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool expand = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: _t(14, FontWeight.w900, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveSubscriptionState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                    width: 84,
                    height: 84,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: _cream,
                      shape: BoxShape.circle,
                    ),
                    child: const Text('🎫', style: TextStyle(fontSize: 42)),
                  )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .rotate(begin: -0.03, end: 0.03, duration: 1200.ms),
              const SizedBox(height: 16),
              Text(
                'subscription_active_conflict_title'.tr(),
                textAlign: TextAlign.center,
                style: _t(19, FontWeight.w900, height: 1.3),
              ),
              const SizedBox(height: 8),
              Text(
                'subscription_active_conflict_desc'.tr(),
                textAlign: TextAlign.center,
                style: _t(13, FontWeight.w600, color: _brown, height: 1.6),
              ),
              if (_quoteErrorMessage?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _sun.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _quoteErrorMessage!,
                    textAlign: TextAlign.center,
                    style: _t(12, FontWeight.w700, color: _brown),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              _emberButton(
                icon: Icons.receipt_long_rounded,
                label: 'my_subscriptions'.tr(),
                expand: true,
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MySubscriptionsPage(),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(foregroundColor: _brown),
                child: Text(
                  'back'.tr(),
                  style: _t(14, FontWeight.w800, color: _brown),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile(
    BuildContext context, {
    required String emoji,
    required String title,
    required String value,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: _peach, width: 1)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 17)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _t(11, FontWeight.w700, color: _brown)),
                const SizedBox(height: 2),
                Text(value, style: _t(14, FontWeight.w800, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountRow(
    BuildContext context, {
    required String label,
    required String value,
    bool emphasize = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasize
                  ? _t(15, FontWeight.w900)
                  : _t(13, FontWeight.w600, color: _brown),
            ),
          ),
          Text(
            value,
            style: _t(
              emphasize ? 18 : 14,
              FontWeight.w900,
              color: valueColor ?? (emphasize ? _ember.last : _ink),
            ),
          ),
        ],
      ),
    );
  }

  String _durationLabel() {
    if (widget.plan.durationMonths == 1) return 'monthly'.tr();
    if (widget.plan.durationMonths == 12) return 'yearly'.tr();
    return '${widget.plan.durationMonths} ${'months'.tr()}';
  }

  String _usageModeLabel(String value) {
    switch (value.toLowerCase()) {
      case 'daily_limited':
        return 'subscription_usage_daily_limited'.tr();
      case 'monthly_pool':
        return 'subscription_usage_monthly_pool'.tr();
      case 'unlimited':
        return 'subscription_unlimited'.tr();
      case 'flexible_total_hours':
        return 'flexible_total_hours'.tr();
      default:
        return value.replaceAll('_', ' ');
    }
  }

  String _formatHours(double value) {
    final normalized = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    return '$normalized ${'hours'.tr()}';
  }

  String _formatCurrency(double amount, String currency) {
    final value = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return '$value $currency';
  }

  double _readAmount(
    Map<String, dynamic>? source,
    List<String> keys, {
    double fallback = 0,
  }) {
    if (source == null) return fallback;
    for (final key in keys) {
      final raw = source[key];
      if (raw is num) return raw.toDouble();
      final parsed = double.tryParse(raw?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  String get _currency =>
      _quote?['currency']?.toString() ?? widget.plan.currency.tr();

  double get _quoteTotal => _readAmount(_quote, [
    'totalPrice',
    'amount',
    'total',
    'grandTotal',
  ], fallback: widget.plan.price);

  /// مبلغ الخصم المطبّق من الكوبون (إن وُجد).
  double get _quoteDiscount =>
      _readAmount(_quote, ['discount', 'discountAmount', 'couponDiscount']);

  /// المبلغ المعتمد للدفع.
  /// عند تطبيق خصم نعتمد إجمالي الـ quote (المبلغ المخفّض الذي رآه العميل
  /// ووافق عليه)، لأن نية الدفع القادمة من الـ backend قد ترجع السعر الأصلي.
  /// بدون خصم نحترم مبلغ نية الدفع إن توفّر.
  double payableAmount(double? intentAmount) {
    if (_quoteDiscount > 0) return _quoteTotal;
    return intentAmount ?? _quoteTotal;
  }

  Future<void> _showHolderPhotoSourceSheet(BuildContext context) async {
    Widget option(
      BuildContext sheetContext,
      String emoji,
      String label,
      ImageSource value,
    ) {
      return Expanded(
        child: GestureDetector(
          onTap: () => Navigator.of(sheetContext).pop(value),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Column(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: _t(13, FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _peach,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'subscription_holder_photo_title'.tr(),
                  style: _t(17, FontWeight.w900),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    option(
                      sheetContext,
                      '📷',
                      'subscription_holder_photo_pick_camera'.tr(),
                      ImageSource.camera,
                    ),
                    const SizedBox(width: 12),
                    option(
                      sheetContext,
                      '🖼️',
                      'subscription_holder_photo_pick_gallery'.tr(),
                      ImageSource.gallery,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (source == null) return;
    await _pickAndUploadHolderPhoto(source);
  }

  Future<void> _pickAndUploadHolderPhoto(ImageSource source) async {
    final pickedFile = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (pickedFile == null) return;
    final pickedBytes = await pickedFile.readAsBytes();

    if (!mounted) return;
    setState(() {
      _holderPhotoBytes = pickedBytes;
      _holderPhotoError = null;
      _isUploadingHolderPhoto = true;
    });

    try {
      final multipartFile = await MultipartFile.fromFile(
        pickedFile.path,
        filename: pickedFile.name,
      );
      final imageUrl = await sl<SubscriptionRepository>().uploadHolderPhoto(
        file: multipartFile,
      );

      if (!mounted) return;
      setState(() {
        _holderImageUrl = imageUrl;
        _isUploadingHolderPhoto = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _holderImageUrl = null;
        _holderPhotoBytes = null;
        _isUploadingHolderPhoto = false;
        _holderPhotoError = 'subscription_holder_photo_failed'.tr();
      });
    }
  }

  void _removeHolderPhoto() {
    setState(() {
      _holderPhotoBytes = null;
      _holderImageUrl = null;
      _holderPhotoError = null;
      _isUploadingHolderPhoto = false;
    });
  }

  void _showPaymentMethodSheet(BuildContext pageContext, String purchaseId) {
    final total = _quoteTotal;
    final authState = pageContext.read<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : null;
    final walletBalance = user?.wallet?.balance ?? 0.0;
    final hasEnoughBalance = walletBalance >= total;

    showModalBottomSheet(
      context: pageContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        decoration: const BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _peach,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'select_payment_method'.tr(),
                      style: _t(20, FontWeight.w900),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: _ember),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _formatCurrency(total, _currency),
                      style: _t(13, FontWeight.w900, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              BlocProvider(
                create: (_) {
                  final cubit = GetIt.instance<WalletCubit>();
                  if (cubit.state is WalletInitial) {
                    cubit.loadWallet();
                  }
                  return cubit;
                },
                child: BlocBuilder<WalletCubit, WalletState>(
                  builder: (_, walletState) {
                    double currentBalance = walletBalance;
                    bool currentHasEnough = hasEnoughBalance;

                    if (walletState is WalletLoaded) {
                      currentBalance = walletState.wallet.balance;
                      currentHasEnough = currentBalance >= total;
                    }

                    return Column(
                      children: [
                        _buildPaymentMethodTile(
                          emoji: '💳',
                          title: 'credit_card'.tr(),
                          subtitle: 'visa_mastercard'.tr(),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _startPayment(
                              pageContext,
                              purchaseId,
                              'credit_card',
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        _buildPaymentMethodTile(
                          emoji: '👛',
                          title: 'pay_with_wallet'.tr(),
                          subtitle: currentHasEnough
                              ? '${'wallet_balance'.tr()}: ${formatWalletMoney(currentBalance, 'currency'.tr())}'
                              : 'insufficient_balance'.tr(),
                          enabled: currentHasEnough,
                          onTap: currentHasEnough
                              ? () {
                                  Navigator.pop(sheetContext);
                                  _startPayment(
                                    pageContext,
                                    purchaseId,
                                    'wallet',
                                  );
                                }
                              : null,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startPayment(
    BuildContext blocContext,
    String purchaseId,
    String method,
  ) {
    _selectedPaymentMethod = method;
    payments_di.initPayments();
    blocContext.read<PaymentCubit>().payForSubscriptionPurchase(
      subscriptionPurchaseId: purchaseId,
      amount: _quoteTotal,
      method: method,
    );
  }

  Widget _buildPaymentMethodTile({
    required String emoji,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap?.call();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _cream,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _t(15, FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: _t(
                        12,
                        FontWeight.w600,
                        color: enabled ? _brown : _red,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: enabled ? _ember.first : _brown,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _retryQuote(BuildContext blocContext) {
    setState(() {
      _isQuoteLoading = true;
      _isSubmitting = false;
      _hasActiveSubscriptionConflict = false;
      _quoteErrorMessage = null;
    });
    blocContext.read<SubscriptionPurchaseCubit>().fetchQuote(
      widget.plan.id,
      couponCode: _couponCode,
    );
  }
}

/// The progress caterpillar: four body segments that fill in ember as the
/// steps are done, with a little head crawling to the newest one. It turns
/// into a butterfly once everything is ready.
class _Caterpillar extends StatelessWidget {
  const _Caterpillar({required this.done});

  final List<bool> done;

  static const _labels = [
    'subscription_step_plan',
    'subscription_step_holder',
    'subscription_step_payment',
    'subscription_step_terms',
  ];

  @override
  Widget build(BuildContext context) {
    final count = done.where((d) => d).length;
    final total = done.length;
    final complete = count == total;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'subscription_steps_progress'.tr(args: ['$count', '$total']),
                  style: _t(12, FontWeight.w800, color: _brown),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: complete ? _green : _sun.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count/$total',
                  textDirection: TextDirection.ltr,
                  style: _t(
                    11,
                    FontWeight.w900,
                    color: complete ? Colors.white : _ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    for (var i = 0; i < total; i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Expanded(
                        child: AnimatedContainer(
                          duration: Duration(milliseconds: 300 + i * 80),
                          curve: Curves.easeOutBack,
                          height: i < count ? 16 : 12,
                          decoration: BoxDecoration(
                            gradient: i < count
                                ? const LinearGradient(colors: _ember)
                                : null,
                            color: i < count ? null : _peach,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                AnimatedAlign(
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutBack,
                  alignment: AlignmentDirectional(-1 + 2 * count / total, 0),
                  child:
                      Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: complete ? _green : _ember.first,
                                width: 2,
                              ),
                            ),
                            child: Transform.flip(
                              // The emoji faces left; turn it to crawl
                              // toward the end of the row.
                              flipX: !rtl,
                              child: Text(
                                complete ? '🦋' : '🐛',
                                style: const TextStyle(fontSize: 18),
                              ),
                            ),
                          )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .moveY(begin: 0, end: -3, duration: 500.ms),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < total; i++)
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (done[i]) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: _green,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          _labels[i].tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(
                            11,
                            FontWeight.w800,
                            color: done[i] ? _green : _brown,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A dashed line, vertical by default.
class _DashPainter extends CustomPainter {
  const _DashPainter({required this.color, this.horizontal = false});

  final Color color;
  final bool horizontal;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final length = horizontal ? size.width : size.height;
    for (double p = 0; p < length; p += 9) {
      final end = (p + 5).clamp(0, length).toDouble();
      if (horizontal) {
        canvas.drawLine(Offset(p, 1), Offset(end, 1), paint);
      } else {
        canvas.drawLine(Offset(1, p), Offset(1, end), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) =>
      old.color != color || old.horizontal != horizontal;
}

/// Dashed rounded frame for the empty photo drop zone.
class _DashedFramePainter extends CustomPainter {
  const _DashedFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1.5),
      const Radius.circular(17),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (double d = 0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedFramePainter old) => old.color != color;
}
