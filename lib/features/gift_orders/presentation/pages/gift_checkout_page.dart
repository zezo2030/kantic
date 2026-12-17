import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/utils/saudi_phone_utils.dart';
import '../../../../core/widgets/coupon_field.dart';
import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../auth/presentation/widgets/saudi_phone_text_form_field.dart';
import '../../../offer_products/data/models/offer_product_model.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../../subscriptions/data/models/subscription_plan_model.dart';
import '../../../subscriptions/domain/repositories/subscription_repository.dart';
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../data/models/gift_order_models.dart';
import '../cubit/gift_checkout_cubit.dart';
import 'gift_moyasar_payment_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

String _money(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

class GiftCheckoutPage extends StatefulWidget {
  final String giftType;
  final String sourceProductId;
  final String branchId;
  final String title;
  final String? description;
  final double price;
  final String currency;
  final String badgeLabel;

  const GiftCheckoutPage({
    super.key,
    required this.giftType,
    required this.sourceProductId,
    required this.branchId,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    required this.badgeLabel,
  });

  factory GiftCheckoutPage.forOffer(OfferProductModel product) {
    return GiftCheckoutPage(
      giftType: 'offer',
      sourceProductId: product.id,
      branchId: product.branchId,
      title: product.title,
      description: product.description,
      price: product.price,
      currency: product.currency,
      badgeLabel: 'buy_offer',
    );
  }

  factory GiftCheckoutPage.forSubscription(SubscriptionPlanModel plan) {
    return GiftCheckoutPage(
      giftType: 'subscription',
      sourceProductId: plan.id,
      branchId: plan.branchId,
      title: plan.title,
      description: plan.description,
      price: plan.price,
      currency: plan.currency,
      badgeLabel: 'my_subscriptions',
    );
  }

  @override
  State<GiftCheckoutPage> createState() => _GiftCheckoutPageState();
}

class _GiftCheckoutPageState extends State<GiftCheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final List<TextEditingController> _additionalPhoneControllers = [];
  final _messageController = TextEditingController();
  final _holderNameController = TextEditingController();
  final _imagePicker = ImagePicker();

  bool _showSenderInfo = true;
  bool _quoteDirty = true;
  bool _awaitingGiftPayment = false;
  bool _showValidationErrors = false;
  bool _isUploadingHolderPhoto = false;
  String _selectedPaymentMethod = 'credit_card';
  GiftQuoteModel? _quote;
  String? _latestGiftOrderId;
  String? _latestClaimUrl;
  Uint8List? _holderPhotoBytes;
  String? _holderImageUrl;
  String? _holderPhotoError;

  bool get _isSubscriptionGift => widget.giftType == 'subscription';

  String? _couponCode;

  Widget _buildCouponCard(BuildContext blocContext) {
    return CouponField(
      amount: _giftBaseAmount,
      branchId: widget.branchId,
      onChanged: (result) {
        setState(() {
          _couponCode = result?.code;
          _quoteDirty = true;
        });
      },
    );
  }

  double get _giftBaseAmount => _quote?.subtotal ?? widget.price;

  double get _giftDiscount => _quote?.discount ?? 0;

  double get _giftNetAmount => (_giftBaseAmount - _giftDiscount) < 0
      ? 0
      : _giftBaseAmount - _giftDiscount;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_markQuoteDirty);
    _messageController.addListener(_markQuoteDirty);
  }

  @override
  void dispose() {
    _phoneController.removeListener(_markQuoteDirty);
    _messageController.removeListener(_markQuoteDirty);
    _phoneController.dispose();
    for (final controller in _additionalPhoneControllers) {
      controller.removeListener(_markQuoteDirty);
      controller.dispose();
    }
    _messageController.dispose();
    _holderNameController.dispose();
    super.dispose();
  }

  void _markQuoteDirty() {
    if (!_quoteDirty) {
      setState(() => _quoteDirty = true);
    }
  }

  String? _validatePhone(String? value) {
    final e164 = SaudiPhoneUtils.toE164(value ?? '');
    if (!SaudiPhoneUtils.isValidSaudiMobile(e164)) {
      return 'gift_recipient_phone_invalid'.tr();
    }
    return null;
  }

  String get _recipientPhone => SaudiPhoneUtils.toE164(_phoneController.text);
  List<String> get _additionalRecipientPhones => _additionalPhoneControllers
      .map((controller) => SaudiPhoneUtils.toE164(controller.text))
      .toList(growable: false);

  void _addRecipient() {
    final controller = TextEditingController()..addListener(_markQuoteDirty);
    setState(() {
      _additionalPhoneControllers.add(controller);
      _quoteDirty = true;
    });
  }

  void _removeRecipient(int index) {
    late final TextEditingController controller;
    setState(() {
      controller = _additionalPhoneControllers.removeAt(index);
      _quoteDirty = true;
    });
    controller.removeListener(_markQuoteDirty);
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    payments_di.initPayments();

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => GetIt.instance<GiftCheckoutCubit>()),
        BlocProvider.value(value: payments_di.sl<PaymentCubit>()),
      ],
      child: Builder(
        builder: (blocContext) => MultiBlocListener(
          listeners: [
            BlocListener<GiftCheckoutCubit, GiftCheckoutState>(
              listener: (context, state) {
                if (state is GiftCheckoutQuoteReady) {
                  setState(() {
                    _quote = state.quote;
                    _quoteDirty = false;
                  });
                } else if (state is GiftCheckoutOrderCreated) {
                  _latestGiftOrderId = state.order.id;
                  _latestClaimUrl = state.order.claimUrl;
                  _awaitingGiftPayment = true;
                  context.read<PaymentCubit>().payForGiftOrder(
                    giftOrderId: state.order.id,
                    amount: _giftNetAmount,
                    method: _selectedPaymentMethod,
                  );
                } else if (state is GiftCheckoutError) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.message)));
                }
              },
            ),
            BlocListener<PaymentCubit, PaymentState>(
              listener: (context, state) async {
                if (!_awaitingGiftPayment) return;
                if (state is PaymentSuccess) {
                  _awaitingGiftPayment = false;
                  if (ModalRoute.of(context)?.isCurrent != true) return;
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.giftShareReady,
                    (route) => route.isFirst,
                    arguments: {
                      'giftOrderId': _latestGiftOrderId,
                      'claimUrl': _latestClaimUrl,
                      'recipientPhone': _recipientPhone,
                      'title': widget.title,
                    },
                  );
                } else if (state is PaymentIntentCreated) {
                  if (_selectedPaymentMethod == 'wallet') {
                    return;
                  }

                  final redirect = state.intent.redirectUrl;
                  if (redirect != null && redirect.isNotEmpty) {
                    return;
                  }

                  if (_latestGiftOrderId == null) {
                    return;
                  }

                  final paid = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => GiftMoyasarPaymentPage(
                        giftOrderId: _latestGiftOrderId!,
                        paymentId: state.intent.paymentId,
                        amount: state.intent.amount ?? _giftNetAmount,
                      ),
                    ),
                  );
                  if (!context.mounted) return;
                  if (paid == true) {
                    _awaitingGiftPayment = false;
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.giftShareReady,
                      (route) => route.isFirst,
                      arguments: {
                        'giftOrderId': _latestGiftOrderId,
                        'claimUrl': _latestClaimUrl,
                        'recipientPhone': _recipientPhone,
                        'title': widget.title,
                      },
                    );
                  }
                } else if (state is PaymentFailure) {
                  _awaitingGiftPayment = false;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.message)));
                }
              },
            ),
          ],
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: _cream,
              body: SafeArea(
                bottom: false,
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _TopBar(),
                        _buildHeroCard(blocContext),
                        const SizedBox(height: 22),
                        _buildRecipientCard(blocContext),
                        const SizedBox(height: 14),
                        if (_isSubscriptionGift) ...[
                          _buildHolderNameCard(blocContext),
                          const SizedBox(height: 14),
                          _buildHolderPhotoCard(blocContext),
                          const SizedBox(height: 14),
                        ],
                        _buildMessageCard(blocContext),
                        const SizedBox(height: 14),
                        _buildCouponCard(blocContext),
                        const SizedBox(height: 14),
                        if (_quote != null) _buildQuoteCard(blocContext),
                      ],
                    ),
                  ),
                ),
              ),
              bottomNavigationBar: _buildBottomBar(blocContext),
            ),
          ),
        ),
      ),
    );
  }

  /// The live greeting card: it redraws as the user types the phone,
  /// message and child name, and as they toggle the sender switch.
  Widget _buildHeroCard(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _phoneController,
        _messageController,
        _holderNameController,
      ]),
      builder: (context, _) {
        final authState = context.read<AuthCubit>().state;
        final senderName = authState is Authenticated
            ? authState.user.name.trim()
            : '';
        final phone = _phoneController.text.trim();
        final e164 = SaudiPhoneUtils.toE164(phone);
        final shownPhone = SaudiPhoneUtils.isValidSaudiMobile(e164)
            ? e164
            : phone;
        final message = _messageController.text.trim();
        final childName = _holderNameController.text.trim();
        final extra = _isSubscriptionGift
            ? 0
            : _additionalPhoneControllers.length;

        return _LiveCard(
          title: widget.title,
          price: '${_money(widget.price)} ${widget.currency}',
          toText: shownPhone,
          extraRecipients: extra,
          message: message,
          fromText: _showSenderInfo
              ? (senderName.isEmpty ? '🙂' : senderName)
              : 'gift_card_anonymous'.tr(),
          isAnonymous: !_showSenderInfo,
          childName: _isSubscriptionGift ? childName : null,
          childPhoto: _isSubscriptionGift ? _holderPhotoBytes : null,
        );
      },
    );
  }

  Widget _buildRecipientCard(BuildContext context) {
    return _buildSurfaceCard(
      context,
      emoji: '📮',
      title: 'gift_recipient_title'.tr(),
      subtitle: 'gift_recipient_subtitle'.tr(),
      child: Column(
        children: [
          SaudiPhoneTextFormField(
            controller: _phoneController,
            hintText: 'gift_recipient_phone_hint'.tr(),
            validator: _validatePhone,
            leadingPhoneIcon: true,
          ),
          if (!_isSubscriptionGift) ...[
            for (
              var index = 0;
              index < _additionalPhoneControllers.length;
              index++
            ) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SaudiPhoneTextFormField(
                      controller: _additionalPhoneControllers[index],
                      hintText: 'gift_recipient_phone_hint'.tr(),
                      validator: _validatePhone,
                      leadingPhoneIcon: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'remove'.tr(),
                    child: GestureDetector(
                      onTap: () => _removeRecipient(index),
                      child: Container(
                        width: 44,
                        height: 44,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: _peach,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Iconsax.trash,
                          color: _ember.last,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ).animate().fadeIn(duration: 220.ms).slideY(begin: -0.2),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _addRecipientChip(context),
            ),
          ],
          const SizedBox(height: 14),
          _senderToggle(),
        ],
      ),
    );
  }

  Widget _addRecipientChip(BuildContext context) {
    final enabled = _additionalPhoneControllers.length < 9;
    return GestureDetector(
      onTap: enabled ? _addRecipient : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: _cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Iconsax.add, size: 16, color: _ember.last),
              const SizedBox(width: 6),
              Text(
                context.locale.languageCode == 'ar'
                    ? 'إضافة مستلم آخر'
                    : 'Add another recipient',
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: _ember.last,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Show my name" as a playful pill toggle with a mask / smile face.
  Widget _senderToggle() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _showSenderInfo = !_showSenderInfo;
          _quoteDirty = true;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Text(
              _showSenderInfo ? '😊' : '🤫',
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'gift_show_sender_info'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'gift_show_sender_info_hint'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _brown,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 50,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                gradient: _showSenderInfo
                    ? const LinearGradient(colors: _ember)
                    : null,
                color: _showSenderInfo ? null : _peach,
                borderRadius: BorderRadius.circular(15),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                alignment: _showSenderInfo
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageCard(BuildContext context) {
    return _buildSurfaceCard(
      context,
      emoji: '✍️',
      title: 'gift_message_title'.tr(),
      subtitle: 'gift_message_subtitle'.tr(),
      child: TextFormField(
        controller: _messageController,
        maxLines: 4,
        maxLength: 500,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: _ink,
          height: 1.6,
        ),
        decoration: _fieldDecoration(hint: 'gift_message_hint'.tr()),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    Widget? prefixIcon,
    String? errorText,
  }) {
    OutlineInputBorder border(Color c, [double w = 1.5]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: _brown.withValues(alpha: 0.6),
      ),
      prefixIcon: prefixIcon,
      errorText: errorText,
      filled: true,
      fillColor: _cream,
      counterStyle: const TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 11,
        color: _brown,
      ),
      border: border(_peach),
      enabledBorder: border(_peach),
      disabledBorder: border(_peach),
      focusedBorder: border(_ember.first, 2),
      errorBorder: border(Colors.redAccent),
      focusedErrorBorder: border(Colors.redAccent, 2),
    );
  }

  Widget _buildQuoteCard(BuildContext context) {
    final quote = _quote!;
    return _buildSurfaceCard(
      context,
      emoji: '🧾',
      title: 'gift_quote_title'.tr(),
      subtitle: 'gift_quote_subtitle'.tr(),
      child: Column(
        children: [
          _buildAmountRow(
            context,
            'subscription_base_price'.tr(),
            quote.subtotal,
          ),
          if (quote.discount > 0)
            _buildAmountRow(
              context,
              'subscription_discount'.tr(),
              -quote.discount,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: List.generate(
                30,
                (i) => Expanded(
                  child: Container(
                    height: 2,
                    color: i.isEven ? _peach : Colors.transparent,
                  ),
                ),
              ),
            ),
          ),
          _buildAmountRow(
            context,
            'gift_total'.tr(),
            _giftNetAmount,
            emphasize: true,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _sun.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Text('⏳', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'gift_claim_window'.tr(args: ['${quote.claimExpiryDays}']),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.15);
  }

  Widget _buildBottomBar(BuildContext context) {
    final checkoutState = context.watch<GiftCheckoutCubit>().state;
    final paymentState = context.watch<PaymentCubit>().state;
    final isBusy =
        checkoutState is GiftCheckoutLoading || paymentState is PaymentLoading;
    final shouldPreview = _quote == null || _quoteDirty;

    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: GestureDetector(
        onTap: isBusy
            ? null
            : () {
                HapticFeedback.lightImpact();
                _handlePrimaryAction(context);
              },
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: isBusy ? 0.6 : 1,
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
                if (isBusy)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  Text(
                    shouldPreview ? '🧾' : '💌',
                    style: const TextStyle(fontSize: 20),
                  ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    shouldPreview
                        ? 'gift_preview_button'.tr()
                        : 'gift_send_button'.tr(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (!shouldPreview) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_money(_giftNetAmount)} ${_quote?.currency ?? widget.currency}',
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: _ember.last,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handlePrimaryAction(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;

    if (_isSubscriptionGift) {
      final holderName = _holderNameController.text.trim();
      if (holderName.isEmpty || _holderImageUrl == null) {
        setState(() => _showValidationErrors = true);
        return;
      }
    }

    final cubit = context.read<GiftCheckoutCubit>();
    if (_quote == null || _quoteDirty) {
      await cubit.fetchQuote(
        giftType: widget.giftType,
        sourceProductId: widget.sourceProductId,
        branchId: widget.branchId,
        recipientPhone: _recipientPhone,
        additionalRecipientPhones: _additionalRecipientPhones,
        showSenderInfo: _showSenderInfo,
        giftMessage: _messageController.text.trim(),
        couponCode: _couponCode,
      );
      return;
    }

    _showPaymentMethodSheet(context);
  }

  void _showPaymentMethodSheet(BuildContext pageContext) {
    final total = _giftNetAmount;
    final currency = _quote?.currency ?? widget.currency;
    final authState = pageContext.read<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : null;
    final walletBalance = user?.wallet?.balance ?? 0.0;
    final hasEnoughBalance = walletBalance >= total;

    showModalBottomSheet(
      context: pageContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(sheetContext).padding.bottom + 20,
        ),
        decoration: const BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text('💌', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'select_payment_method'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${_money(total)} $currency',
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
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
                          _startPayment(pageContext, 'credit_card');
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildPaymentMethodTile(
                        emoji: '👛',
                        title: 'pay_with_wallet'.tr(),
                        subtitle: currentHasEnough
                            ? '${'wallet_balance'.tr()}: ${formatWalletMoney(currentBalance, currency)}'
                            : 'insufficient_balance'.tr(),
                        enabled: currentHasEnough,
                        onTap: currentHasEnough
                            ? () {
                                Navigator.pop(sheetContext);
                                _startPayment(pageContext, 'wallet');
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
    );
  }

  void _startPayment(BuildContext blocContext, String method) {
    _selectedPaymentMethod = method;
    _awaitingGiftPayment = false;
    blocContext.read<GiftCheckoutCubit>().createOrder(
      giftType: widget.giftType,
      sourceProductId: widget.sourceProductId,
      branchId: widget.branchId,
      recipientPhone: _recipientPhone,
      additionalRecipientPhones: _additionalRecipientPhones,
      showSenderInfo: _showSenderInfo,
      giftMessage: _messageController.text.trim(),
      paymentMethod: method,
      holderName: _isSubscriptionGift
          ? _holderNameController.text.trim()
          : null,
      holderImageUrl: _isSubscriptionGift ? _holderImageUrl : null,
      couponCode: _couponCode,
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
        opacity: enabled ? 1 : 0.5,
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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: enabled ? _sun.withValues(alpha: 0.25) : _peach,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: enabled ? _brown : Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: enabled ? _ember.last : _brown,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAmountRow(
    BuildContext context,
    String label,
    double amount, {
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: emphasize ? 15 : 13,
                fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
                color: emphasize ? _ink : _brown,
              ),
            ),
          ),
          Text(
            '${_money(amount)} ${widget.currency}',
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: emphasize ? 20 : 14,
              fontWeight: FontWeight.w900,
              color: emphasize ? _ember.last : (amount < 0 ? _green : _ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHolderNameCard(BuildContext context) {
    final hasName = _holderNameController.text.trim().isNotEmpty;
    return _buildSurfaceCard(
      context,
      emoji: '🧒',
      title: 'subscription_child_name_title'.tr(),
      subtitle: 'subscription_child_name_subtitle'.tr(),
      child: TextField(
        controller: _holderNameController,
        enabled: !_isUploadingHolderPhoto,
        textInputAction: TextInputAction.next,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
        decoration: _fieldDecoration(
          hint: 'subscription_child_name_hint'.tr(),
          prefixIcon: const Icon(Iconsax.user, color: _brown, size: 20),
          errorText: _showValidationErrors && !hasName
              ? 'subscription_child_name_required'.tr()
              : null,
        ),
        onChanged: (_) => setState(() => _showValidationErrors = false),
      ),
    );
  }

  Widget _buildHolderPhotoCard(BuildContext context) {
    final hasPhoto = _holderPhotoBytes != null;
    return _buildSurfaceCard(
      context,
      emoji: '📸',
      title: 'subscription_holder_photo_title'.tr(),
      subtitle: 'subscription_holder_photo_subtitle'.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _holderPhotoError != null ? Colors.redAccent : _peach,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: double.infinity,
                    height: 200,
                    child: hasPhoto
                        ? Image.memory(_holderPhotoBytes!, fit: BoxFit.cover)
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('🖼️', style: TextStyle(fontSize: 46))
                                  .animate(
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .moveY(begin: -3, end: 3, duration: 1200.ms),
                              const SizedBox(height: 10),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Text(
                                  'subscription_holder_photo_hint'.tr(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _brown,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _pillButton(
                                icon: Iconsax.gallery,
                                label: 'subscription_holder_photo_pick_gallery'
                                    .tr(),
                                filled: true,
                                onTap: _isUploadingHolderPhoto
                                    ? null
                                    : () =>
                                          _showHolderPhotoSourceSheet(context),
                              ),
                            ],
                          ),
                  ),
                ),
                if (_isUploadingHolderPhoto) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 6,
                      color: _ember.first,
                      backgroundColor: _peach,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'subscription_holder_photo_uploading'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _brown,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasPhoto) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _pillButton(
                  icon: Iconsax.refresh,
                  label: 'subscription_holder_photo_change'.tr(),
                  filled: true,
                  onTap: _isUploadingHolderPhoto
                      ? null
                      : () => _showHolderPhotoSourceSheet(context),
                ),
                _pillButton(
                  icon: Iconsax.trash,
                  label: 'subscription_holder_photo_remove'.tr(),
                  filled: false,
                  onTap: _isUploadingHolderPhoto ? null : _removeHolderPhoto,
                ),
              ],
            ),
          ],
          if (_holderPhotoError != null) ...[
            const SizedBox(height: 12),
            _errorLine(_holderPhotoError!),
          ],
          if (_showValidationErrors &&
              _holderImageUrl == null &&
              !_isUploadingHolderPhoto) ...[
            const SizedBox(height: 12),
            _errorLine('subscription_holder_photo_required'.tr()),
          ],
        ],
      ),
    );
  }

  Widget _errorLine(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.redAccent,
      ),
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String label,
    required bool filled,
    required VoidCallback? onTap,
  }) {
    final fg = filled ? Colors.white : _ember.last;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: filled ? const LinearGradient(colors: _ember) : null,
            color: filled ? null : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: filled ? null : Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showHolderPhotoSourceSheet(BuildContext context) async {
    Widget option(
      BuildContext sheetContext,
      String emoji,
      String label,
      ImageSource source,
    ) {
      return Expanded(
        child: GestureDetector(
          onTap: () => Navigator.of(sheetContext).pop(source),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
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
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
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
      builder: (sheetContext) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          decoration: const BoxDecoration(
            color: _cream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 18),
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
      final imageUrl = await GetIt.instance<SubscriptionRepository>()
          .uploadHolderPhoto(file: multipartFile);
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

  /// One composer section: emoji badge, title, hint, then its fields.
  Widget _buildSurfaceCard(
    BuildContext context, {
    required String emoji,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _sun.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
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
              'gift_checkout_title'.tr(),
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

/// The greeting card preview. A peach envelope peeks out behind a slightly
/// tilted white card with a postage stamp, "To", the message and "From".
class _LiveCard extends StatelessWidget {
  const _LiveCard({
    required this.title,
    required this.price,
    required this.toText,
    required this.extraRecipients,
    required this.message,
    required this.fromText,
    required this.isAnonymous,
    required this.childName,
    required this.childPhoto,
  });

  final String title;
  final String price;
  final String toText;
  final int extraRecipients;
  final String message;
  final String fromText;
  final bool isAnonymous;
  final String? childName;
  final Uint8List? childPhoto;

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: 11,
      fontWeight: FontWeight.w800,
      color: _brown.withValues(alpha: 0.8),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
          child: Row(
            children: [
              const Text('✨', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Text(
                'gift_card_preview'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _brown,
                ),
              ),
            ],
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            // Envelope behind the card.
            Positioned.fill(
              top: 18,
              child: Transform.rotate(
                angle: 0.035,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
              ),
            ),
            Transform.rotate(
              angle: -0.018,
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: _brown.withValues(alpha: 0.18),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // "To" line and the postage stamp.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('gift_card_to'.tr(), style: labelStyle),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      toText.isEmpty
                                          ? 'gift_recipient_phone_hint'.tr()
                                          : '\u2066$toText\u2069',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'MontserratArabic',
                                        fontSize: toText.isEmpty ? 13 : 16,
                                        fontWeight: FontWeight.w900,
                                        color: toText.isEmpty
                                            ? _brown.withValues(alpha: 0.45)
                                            : _ink,
                                      ),
                                    ),
                                  ),
                                  if (extraRecipients > 0) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _sun,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'gift_card_more'.tr(
                                          args: ['$extraRecipients'],
                                        ),
                                        style: const TextStyle(
                                          fontFamily: 'MontserratArabic',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: _ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _Stamp(price: price),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // The message, written large like a handwritten note.
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: AlignmentDirectional.topStart,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 70),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _cream,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          message.isEmpty
                              ? '“ ${'gift_message_hint'.tr()} ”'
                              : '“ $message ”',
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: message.isEmpty ? 14 : 16,
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            color: message.isEmpty
                                ? _brown.withValues(alpha: 0.45)
                                : _ink,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ),
                    if (childName != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _peach,
                              border: Border.all(color: _sun, width: 2),
                              image: childPhoto != null
                                  ? DecorationImage(
                                      image: MemoryImage(childPhoto!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: childPhoto == null
                                ? const Text(
                                    '🧒',
                                    style: TextStyle(fontSize: 20),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              childName!.isEmpty
                                  ? 'subscription_child_name_hint'.tr()
                                  : childName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: childName!.isEmpty
                                    ? _brown.withValues(alpha: 0.45)
                                    : _ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Gift name on the start side, sender on the end side.
                    Row(
                      children: [
                        const Text('🎁', style: TextStyle(fontSize: 16)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _brown,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text('${'gift_card_from'.tr()} ', style: labelStyle),
                        Flexible(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Text(
                              fromText,
                              key: ValueKey(fromText),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: isAnonymous ? _brown : _ember.last,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // A heart floating on the card corner.
            PositionedDirectional(
              top: -10,
              start: -6,
              child: const Text('💝', style: TextStyle(fontSize: 26))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: -3, end: 3, duration: 1300.ms)
                  .rotate(begin: -0.04, end: 0.04, duration: 1300.ms),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'gift_checkout_subtitle'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _brown,
              height: 1.5,
            ),
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08);
  }
}

/// A small postage stamp with a perforated white edge and the price.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.price});

  final String price;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.06,
      child: CustomPaint(
        painter: const _PerforationPainter(),
        child: Container(
          width: 76,
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _ember,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            children: [
              const Text('🎁', style: TextStyle(fontSize: 22)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  price,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints a white stamp sheet with scalloped (perforated) edges.
class _PerforationPainter extends CustomPainter {
  const _PerforationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = Paint()..color = _peach;
    final shadow = Paint()
      ..color = _brown.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final rect = Offset.zero & size;
    canvas.drawRect(rect.shift(const Offset(0, 2)), shadow);
    canvas.drawRect(rect, sheet);
    // Bite small card-coloured circles out of every edge (perforation).
    final hole = Paint()..color = Colors.white;
    const r = 2.2;
    const gap = 8.0;
    for (var x = gap / 2; x < size.width; x += gap) {
      canvas.drawCircle(Offset(x, 0), r, hole);
      canvas.drawCircle(Offset(x, size.height), r, hole);
    }
    for (var y = gap / 2; y < size.height; y += gap) {
      canvas.drawCircle(Offset(0, y), r, hole);
      canvas.drawCircle(Offset(size.width, y), r, hole);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
