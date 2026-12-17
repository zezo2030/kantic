import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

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
import '../../data/models/offer_product_model.dart';
import '../cubit/offer_booking_cubit.dart';
import 'my_offer_bookings_page.dart';
import 'offer_booking_details_page.dart';
import 'offer_moyasar_payment_page.dart';
import '../../../payments/presentation/pages/payment_success_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

TextStyle _txt(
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

class OfferCheckoutPage extends StatefulWidget {
  final OfferProductModel product;

  const OfferCheckoutPage({super.key, required this.product});

  @override
  State<OfferCheckoutPage> createState() => _OfferCheckoutPageState();
}

class _OfferCheckoutPageState extends State<OfferCheckoutPage> {
  static const int _maxQuantity = 20;

  bool _accepted = false;
  bool _isQuoteLoading = true;
  bool _isSubmitting = false;
  bool _isRefreshingQuote = false;
  bool _hasConflict = false;
  Map<String, dynamic>? _quote;
  String? _quoteErrorMessage;
  String? _latestCreatedBookingId;
  String? _latestCreatedPaymentId;
  String _selectedPaymentMethod = 'credit_card';
  String? _couponCode;
  int _quantity = 1;
  final TextEditingController _phone = TextEditingController();
  final Map<String, int> _selectedAddOnQtyById = {};

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  bool get _isTicket => widget.product.offerCategory == 'ticket_based';

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<OfferBookingCubit>()
            ..fetchQuote(
              offerProductId: widget.product.id,
              quantity: _quantity,
            ),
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
                      if (ModalRoute.of(context)?.isCurrent != true) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaymentSuccessPage(
                            paymentId:
                                state.result.transactionId ??
                                _latestCreatedPaymentId ??
                                '',
                            offerBookingId: _latestCreatedBookingId,
                          ),
                        ),
                        (route) => route.isFirst,
                      );
                    } else if (state is PaymentIntentCreated) {
                      _latestCreatedPaymentId = state.intent.paymentId;
                      if (_selectedPaymentMethod == 'wallet') {
                        return;
                      }

                      final redirect = state.intent.redirectUrl;
                      if (redirect != null && redirect.isNotEmpty) {
                        return;
                      }

                      final bookingId = _latestCreatedBookingId;
                      if (bookingId == null || bookingId.isEmpty) {
                        return;
                      }

                      final paid = await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder: (_) => OfferMoyasarPaymentPage(
                            offerBookingId: bookingId,
                            paymentId: state.intent.paymentId,
                            amount: state.intent.amount ?? _quoteTotal,
                          ),
                        ),
                      );

                      if (!context.mounted) return;
                      if (paid == true) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PaymentSuccessPage(
                              paymentId: state.intent.paymentId,
                              offerBookingId: bookingId,
                            ),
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
                BlocListener<OfferBookingCubit, OfferBookingFlowState>(
                  listener: (context, state) {
                    if (state is OfferBookingFlowQuoteReady) {
                      setState(() {
                        _quote = state.quote;
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _isRefreshingQuote = false;
                        _hasConflict = false;
                        _quoteErrorMessage = null;
                      });
                    }

                    if (state is OfferBookingFlowLoading &&
                        _quote != null &&
                        !_isRefreshingQuote) {
                      setState(() => _isSubmitting = true);
                    }

                    if (state is OfferBookingFlowConflict) {
                      setState(() {
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _isRefreshingQuote = false;
                        _hasConflict = true;
                        _quoteErrorMessage = state.message;
                      });
                    }

                    if (state is OfferBookingFlowCreated) {
                      setState(() {
                        _isSubmitting = false;
                        _isRefreshingQuote = false;
                      });
                      final result = state.result;
                      final paymentRequired =
                          result['paymentRequired'] == true ||
                          (result['paymentStatus']?.toString().toLowerCase() !=
                              'paid');
                      final bookingId = result['id']?.toString() ?? '';
                      _latestCreatedBookingId = bookingId;

                      if (!paymentRequired && bookingId.isNotEmpty) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                OfferBookingDetailsPage(bookingId: bookingId),
                          ),
                        );
                        return;
                      }

                      if (bookingId.isNotEmpty) {
                        _showPaymentMethodSheet(context, bookingId);
                      }
                    }

                    if (state is OfferBookingFlowError) {
                      setState(() {
                        _isQuoteLoading = false;
                        _isSubmitting = false;
                        _isRefreshingQuote = false;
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
                    Expanded(child: _buildContent(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_isQuoteLoading) return _buildLoadingState();
    if (_hasConflict) return _buildConflictState(context);
    if (_quote == null) return _buildQuoteErrorState(context);

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildBasket(context),
              if (widget.product.includedAddOns.isNotEmpty) ...[
                const SizedBox(height: 22),
                _buildOfferAddOnsCard(context),
              ],
              const SizedBox(height: 22),
              _buildBillingCard(context),
              const SizedBox(height: 16),
              _buildCouponCard(context),
              const SizedBox(height: 16),
              RewardChoiceCard(
                branchId: widget.product.branchId,
                productType: 'offer',
                productId: widget.product.id,
                quantity: _quantity,
                amount: _quoteTotal,
                enabled: !_isSubmitting,
              ),
              const SizedBox(height: 16),
              _buildPhoneCard(context),
              const SizedBox(height: 16),
              _buildTermsCard(context),
              const SizedBox(height: 12),
              _buildAcceptanceCard(context),
            ],
          ),
        ),
        _buildBottomActionBar(context),
        if (_isSubmitting)
          ColoredBox(
            color: _cream.withValues(alpha: 0.7),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🧺', style: TextStyle(fontSize: 46))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: -6, end: 4, duration: 500.ms),
                  const SizedBox(height: 12),
                  CircularProgressIndicator(color: _ember.last),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'offer_checkout'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _txt(22, FontWeight.w900),
            ),
          ),
          const Text('🛒', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 900.ms),
        ],
      ),
    );
  }

  /// The basket: a woven card with a handle; the offer and every selected
  /// add-on drop into it as items.
  Widget _buildBasket(BuildContext blocContext) {
    final p = widget.product;
    final unit = p.price;
    final selectedAddOns = p.includedAddOns.where((a) {
      final id = _offerAddOnId(a);
      return id != null && (_selectedAddOnQtyById[id] ?? 0) > 0;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Basket handle.
        SizedBox(height: 34, child: CustomPaint(painter: _HandlePainter())),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(18),
              bottom: Radius.circular(30),
            ),
            border: Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.13),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: CustomPaint(
            painter: _WeavePainter(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Ember rim of the basket.
                Container(
                  height: 10,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: _ember),
                  ),
                ),
                if (_isRefreshingQuote)
                  LinearProgressIndicator(
                    minHeight: 2,
                    color: _ember.first,
                    backgroundColor: _peach,
                  )
                else
                  const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'offer_summary'.tr(),
                            style: _txt(15, FontWeight.w900),
                          ),
                          const Spacer(),
                          _Pill(
                            text: '🧺 ${_basketCount()}',
                            color: _ember.last,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _BasketItem(
                        emoji: _isTicket ? '🎟️' : '⏰',
                        title: p.title,
                        subtitle: p.canRepeatInSameOrder
                            ? '${_formatCurrency(unit, _currency)} × $_quantity'
                            : _formatCurrency(unit, _currency),
                        price: _formatCurrency(unit * _quantity, _currency),
                        trailing: p.canRepeatInSameOrder
                            ? _Stepper(
                                value: _quantity,
                                canDec: !_isRefreshingQuote && _quantity > 1,
                                canInc:
                                    !_isRefreshingQuote &&
                                    _quantity < _maxQuantity,
                                onDec: () =>
                                    _changeQuantity(blocContext, _quantity - 1),
                                onInc: () =>
                                    _changeQuantity(blocContext, _quantity + 1),
                              )
                            : null,
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: _buildFacts()),
                      for (final addOn in selectedAddOns)
                        _buildBasketAddOn(blocContext, addOn),
                      if ((p.description ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _cream,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            p.description!.trim(),
                            style: _txt(
                              12.5,
                              FontWeight.w500,
                              color: _brown,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, end: 0);
  }

  int _basketCount() =>
      _quantity +
      _selectedAddOnQtyById.values.fold<int>(0, (s, q) => s + (q > 0 ? q : 0));

  /// Offer details printed as small tags under the main basket item.
  List<Widget> _buildFacts() {
    final facts = <Widget>[];
    final p = widget.product;
    if (p.offerCategory == 'ticket_based' && p.ticketConfig != null) {
      final tc = p.ticketConfig!;
      final paid = tc['paidTicketCount'] ?? tc['ticketCount'];
      if (paid != null) {
        facts.add(_Pill(text: '🎟️ ${'ticket_count'.tr()}: $paid'));
      }
    }
    if (p.offerCategory == 'hour_based' && p.hoursConfig != null) {
      final hc = p.hoursConfig!;
      final h = hc['totalHours'] ?? hc['durationHours'];
      if (h != null) {
        facts.add(
          _Pill(
            text: '⏰ ${'subscriptions_total_hours'.tr()}: $h ${'hours'.tr()}',
          ),
        );
      }
    }
    if (facts.isEmpty) {
      facts.add(
        _Pill(
          text:
              '${'offer_type'.tr()}: ${_isTicket ? 'ticket'.tr() : 'hours'.tr()}',
        ),
      );
    }
    if (p.isGiftable) {
      facts.add(_Pill(text: '🎁 ${'subscription_giftable'.tr()}'));
    }
    return facts;
  }

  Widget _buildBasketAddOn(BuildContext blocContext, Map<String, dynamic> a) {
    final id = _offerAddOnId(a)!;
    final qty = _selectedAddOnQtyById[id] ?? 0;
    final price = _offerAddOnPrice(a);
    final name = _offerAddOnName(a);

    return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _BasketItem(
            emoji: '✨',
            title: name.isEmpty ? 'add_ons'.tr() : name,
            subtitle: '${_formatCurrency(price, _currency)} × $qty',
            price: _formatCurrency(price * qty, _currency),
            small: true,
            trailing: _Stepper(
              value: qty,
              canDec: !_isRefreshingQuote && qty > 1,
              canInc: !_isRefreshingQuote,
              onDec: () => _changeAddOnQty(blocContext, id, qty - 1),
              onInc: () => _changeAddOnQty(blocContext, id, qty + 1),
            ),
          ),
        )
        // Each add-on "drops" into the basket when selected.
        .animate(key: ValueKey('basket_$id'))
        .fadeIn(duration: 200.ms)
        .slideY(begin: -0.9, end: 0, duration: 450.ms, curve: Curves.bounceOut);
  }

  Widget _buildOfferAddOnsCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          emoji: '✨',
          title: 'add_ons'.tr(),
          subtitle: 'select_addons'.tr(),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.product.includedAddOns
              .map((addOn) => _buildAddOnSelectorRow(context, addOn))
              .toList(),
        ),
      ],
    );
  }

  void _changeQuantity(BuildContext blocContext, int next) {
    final clamped = next.clamp(1, _maxQuantity);
    if (clamped == _quantity) return;
    setState(() => _quantity = clamped);
    _refreshQuote(blocContext);
  }

  /// One add-on as a toggle chip; selecting it drops it into the basket.
  Widget _buildAddOnSelectorRow(
    BuildContext context,
    Map<String, dynamic> addOn,
  ) {
    final id = _offerAddOnId(addOn);
    final selectedQty = id == null ? 0 : (_selectedAddOnQtyById[id] ?? 0);
    final isSelected = selectedQty > 0;
    final name = _offerAddOnName(addOn);
    final price = _offerAddOnPrice(addOn);
    final enabled = id != null && !_isRefreshingQuote;

    return GestureDetector(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              _setAddOnSelected(context, addOn, !isSelected);
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: id == null ? 0.5 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 14, 7),
          decoration: BoxDecoration(
            gradient: isSelected ? const LinearGradient(colors: _ember) : null,
            color: isSelected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelected ? Colors.transparent : _peach,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : _peach,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isSelected ? Icons.check_rounded : Icons.add_rounded,
                  size: 16,
                  color: isSelected ? Colors.white : _ember.last,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  name.isEmpty ? 'add_ons'.tr() : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _txt(
                    13,
                    FontWeight.w800,
                    color: isSelected ? Colors.white : _ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _formatCurrency(price, _currency),
                style: _txt(
                  12,
                  FontWeight.w900,
                  color: isSelected ? _sun : _ember.last,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBillingCard(BuildContext context) {
    final base = _readAmount(_quote, [
      'basePrice',
      'subtotal',
      'subTotal',
      'price',
    ], fallback: widget.product.price);
    final addons = _readAmount(_quote, ['addonsTotal', 'addOnsTotal']);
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

    return _buildSurfaceCard(
      context,
      emoji: '🧮',
      title: 'billing_details'.tr(),
      subtitle: 'offer_billing_hint'.tr(),
      child: Column(
        children: [
          _buildAmountRow(
            context,
            label: 'subscription_base_price'.tr(),
            value: _formatCurrency(base, _currency),
          ),
          if (addons > 0)
            _buildAmountRow(
              context,
              label: 'add_ons'.tr(),
              value: _formatCurrency(addons, _currency),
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
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _peach),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'offer_due_today'.tr(),
                    style: _txt(14, FontWeight.w900),
                  ),
                ),
                Text(
                  _formatCurrency(_quoteTotal, _currency),
                  style: _txt(18, FontWeight.w900, color: _ember.last),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCouponCard(BuildContext blocContext) {
    final base = _readAmount(_quote, [
      'basePrice',
      'subtotal',
      'subTotal',
      'price',
    ], fallback: widget.product.price);
    final addons = _readAmount(_quote, ['addonsTotal', 'addOnsTotal']);
    return CouponField(
      amount: base + addons,
      branchId: widget.product.branchId,
      productType: 'offer',
      productId: widget.product.id,
      enabled: !_isRefreshingQuote && !_isSubmitting,
      onChanged: (result) {
        setState(() => _couponCode = result?.code);
        _refreshQuote(blocContext);
      },
    );
  }

  Widget _buildPhoneCard(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: 1.5),
    );

    return _buildSurfaceCard(
      context,
      emoji: '📞',
      title: 'contact_info'.tr(),
      subtitle: 'phone_optional'.tr(),
      child: TextField(
        controller: _phone,
        style: _txt(14, FontWeight.w700),
        decoration: InputDecoration(
          hintText: 'phone_optional'.tr(),
          hintStyle: _txt(13, FontWeight.w500, color: _brown),
          filled: true,
          fillColor: _cream,
          prefixIcon: Icon(Iconsax.call, size: 20, color: _ember.last),
          border: border(_peach),
          enabledBorder: border(_peach),
          focusedBorder: border(_ember.first),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        keyboardType: TextInputType.phone,
      ),
    );
  }

  Widget _buildTermsCard(BuildContext context) {
    final terms = widget.product.termsAndConditions?.trim();

    return _buildSurfaceCard(
      context,
      emoji: '📜',
      title: 'terms_and_conditions'.tr(),
      subtitle: 'offer_terms_hint'.tr(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          terms == null || terms.isEmpty
              ? 'subscription_terms_unavailable'.tr()
              : terms,
          style: _txt(13, FontWeight.w500, color: _brown, height: 1.7),
        ),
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
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _accepted ? _green.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _accepted ? _green : _peach, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: _accepted ? _green : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accepted ? _green : _brown),
              ),
              child: _accepted
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'accept_terms_offer'.tr(),
                    style: _txt(14, FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'offer_acceptance_note'.tr(),
                    style: _txt(
                      12,
                      FontWeight.w500,
                      color: _brown,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Sticky total bar pinned under the basket.
  Widget _buildBottomActionBar(BuildContext context) {
    final canPay = _accepted && !_isSubmitting && !_isRefreshingQuote;

    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.16),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              // Basket badge with item count.
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _peach,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text('🧺', style: TextStyle(fontSize: 24)),
                  ),
                  PositionedDirectional(
                    top: -6,
                    end: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _ember.last,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '${_basketCount()}',
                        style: _txt(10, FontWeight.w900, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'offer_due_today'.tr(),
                      style: _txt(11, FontWeight.w700, color: _brown),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        _formatCurrency(_quoteTotal, _currency),
                        style: _txt(19, FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: canPay
                    ? () {
                        HapticFeedback.lightImpact();
                        context.read<OfferBookingCubit>().submitBooking(
                          offerProductId: widget.product.id,
                          quantity: _quantity,
                          addOns: _selectedAddOnsPayload(),
                          contactPhone: _phone.text.trim().isEmpty
                              ? null
                              : _phone.text.trim(),
                          acceptedTerms: true,
                          couponCode: _couponCode,
                        );
                      }
                    : null,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: canPay ? 1 : 0.45,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: _ember),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Iconsax.card_send,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'pay_continue'.tr(),
                          style: _txt(14, FontWeight.w900, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
          const Text('🧺', style: TextStyle(fontSize: 60))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -8, end: 6, duration: 600.ms, curve: Curves.easeIn),
          const SizedBox(height: 18),
          SizedBox(
            width: 120,
            child: LinearProgressIndicator(
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: _ember.first,
              backgroundColor: _peach,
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
                  child: const Text('🧺', style: TextStyle(fontSize: 46)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.04, end: 0.04, duration: 900.ms),
            const SizedBox(height: 18),
            Text(
              _quoteErrorMessage?.trim().isNotEmpty == true
                  ? _quoteErrorMessage!
                  : 'payment_info_not_found'.tr(),
              textAlign: TextAlign.center,
              style: _txt(15, FontWeight.w800, height: 1.5),
            ),
            const SizedBox(height: 22),
            _EmberButton(
              icon: Iconsax.refresh,
              label: 'retry'.tr(),
              onTap: () => _retryQuote(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConflictState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.12),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('✋', style: TextStyle(fontSize: 54)).animate().scale(
                begin: const Offset(0.4, 0.4),
                end: const Offset(1, 1),
                duration: 500.ms,
                curve: Curves.elasticOut,
              ),
              const SizedBox(height: 14),
              Text(
                'offer_conflict_title'.tr(),
                textAlign: TextAlign.center,
                style: _txt(19, FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                'offer_conflict_desc'.tr(),
                textAlign: TextAlign.center,
                style: _txt(13.5, FontWeight.w500, color: _brown, height: 1.6),
              ),
              if (_quoteErrorMessage?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Text(
                  _quoteErrorMessage!,
                  textAlign: TextAlign.center,
                  style: _txt(12, FontWeight.w600, color: _brown),
                ),
              ],
              const SizedBox(height: 22),
              _EmberButton(
                icon: Iconsax.receipt_item,
                label: 'my_offer_bookings'.tr(),
                expand: true,
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MyOfferBookingsPage(),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'back'.tr(),
                  style: _txt(14, FontWeight.w800, color: _brown),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(emoji: emoji, title: title, subtitle: subtitle),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildAmountRow(
    BuildContext context, {
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: _txt(13, FontWeight.w600, color: _brown)),
          ),
          Text(
            value,
            style: _txt(13.5, FontWeight.w800, color: valueColor ?? _ink),
          ),
        ],
      ),
    );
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
      _quote?['currency']?.toString() ?? widget.product.currency.tr();

  double get _quoteTotal => _readAmount(_quote, [
    'totalPrice',
    'amount',
    'total',
    'grandTotal',
  ], fallback: widget.product.price);

  String? _offerAddOnId(Map<String, dynamic> addOn) {
    final value = addOn['addonId'] ?? addOn['id'];
    final id = value?.toString().trim();
    return id == null || id.isEmpty ? null : id;
  }

  String _offerAddOnName(Map<String, dynamic> addOn) {
    return (addOn['name'] ?? addOn['title'] ?? '').toString().trim();
  }

  double _offerAddOnPrice(Map<String, dynamic> addOn) {
    final raw = addOn['price'];
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0;
  }

  int _offerAddOnDefaultQty(Map<String, dynamic> addOn) {
    final raw = addOn['quantity'] ?? addOn['defaultQuantity'];
    if (raw is num) return raw.toInt().clamp(1, 999);
    return (int.tryParse(raw?.toString() ?? '') ?? 1).clamp(1, 999);
  }

  List<Map<String, dynamic>> _selectedAddOnsPayload() {
    return _selectedAddOnQtyById.entries
        .where((entry) => entry.value > 0)
        .map((entry) => {'id': entry.key, 'quantity': entry.value})
        .toList();
  }

  void _setAddOnSelected(
    BuildContext blocContext,
    Map<String, dynamic> addOn,
    bool selected,
  ) {
    final id = _offerAddOnId(addOn);
    if (id == null) return;
    setState(() {
      if (selected) {
        _selectedAddOnQtyById[id] = _offerAddOnDefaultQty(addOn);
      } else {
        _selectedAddOnQtyById.remove(id);
      }
    });
    _refreshQuote(blocContext);
  }

  void _changeAddOnQty(BuildContext blocContext, String id, int quantity) {
    setState(() {
      if (quantity < 1) {
        _selectedAddOnQtyById.remove(id);
      } else {
        _selectedAddOnQtyById[id] = quantity.clamp(1, 999);
      }
    });
    _refreshQuote(blocContext);
  }

  void _refreshQuote(BuildContext blocContext) {
    setState(() {
      _isRefreshingQuote = true;
      _quoteErrorMessage = null;
    });
    blocContext.read<OfferBookingCubit>().fetchQuote(
      offerProductId: widget.product.id,
      quantity: _quantity,
      addOns: _selectedAddOnsPayload(),
      couponCode: _couponCode,
    );
  }

  void _showPaymentMethodSheet(BuildContext pageContext, String bookingId) {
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                Expanded(
                  child: Text(
                    'select_payment_method'.tr(),
                    style: _txt(20, FontWeight.w900),
                  ),
                ),
                Text(
                  _formatCurrency(total, _currency),
                  style: _txt(15, FontWeight.w900, color: _ember.last),
                ),
              ],
            ),
            const SizedBox(height: 18),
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
                          _startPayment(pageContext, bookingId, 'credit_card');
                        },
                      ),
                      const SizedBox(height: 12),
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
                                _startPayment(pageContext, bookingId, 'wallet');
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

  void _startPayment(
    BuildContext blocContext,
    String bookingId,
    String method,
  ) {
    _selectedPaymentMethod = method;
    payments_di.initPayments();
    blocContext.read<PaymentCubit>().payForOfferBooking(
      offerBookingId: bookingId,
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
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _txt(15, FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: _txt(
                        12,
                        FontWeight.w600,
                        color: enabled ? _brown : _ember.last,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: _ember.last,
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
      _hasConflict = false;
      _quoteErrorMessage = null;
    });
    blocContext.read<OfferBookingCubit>().fetchQuote(
      offerProductId: widget.product.id,
      quantity: _quantity,
      addOns: _selectedAddOnsPayload(),
      couponCode: _couponCode,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.emoji,
    required this.title,
    required this.subtitle,
  });

  final String emoji;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _peach,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 18)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _txt(15, FontWeight.w900)),
              Text(
                subtitle,
                style: _txt(11.5, FontWeight.w600, color: _brown, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A line item sitting inside the basket.
class _BasketItem extends StatelessWidget {
  const _BasketItem({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.price,
    this.trailing,
    this.small = false,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final String price;
  final Widget? trailing;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: small ? _cream : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: small ? 38 : 48,
            height: small ? 38 : 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: small ? Colors.white : _peach,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(emoji, style: TextStyle(fontSize: small ? 18 : 24)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _txt(small ? 13 : 14.5, FontWeight.w900, height: 1.3),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: _txt(11.5, FontWeight.w600, color: _brown),
                ),
                Text(
                  price,
                  style: _txt(13, FontWeight.w900, color: _ember.last),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.canDec,
    required this.canInc,
    required this.onDec,
    required this.onInc,
  });

  final int value;
  final bool canDec;
  final bool canInc;
  final VoidCallback onDec;
  final VoidCallback onInc;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, bool on, VoidCallback tap) => GestureDetector(
      onTap: on
          ? () {
              HapticFeedback.selectionClick();
              tap();
            }
          : null,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          gradient: on ? const LinearGradient(colors: _ember) : null,
          color: on ? null : _peach,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 16, color: on ? Colors.white : _brown),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, canDec, onDec),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: _txt(15, FontWeight.w900),
            ),
          ),
          btn(Icons.add_rounded, canInc, onInc),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c == null ? _cream : c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c == null ? _peach : Colors.transparent),
      ),
      child: Text(text, style: _txt(11.5, FontWeight.w800, color: c ?? _brown)),
    );
  }
}

class _EmberButton extends StatelessWidget {
  const _EmberButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.expand = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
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
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: _txt(14, FontWeight.w900, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// Rounded arc drawn above the basket as its handle.
class _HandlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.22, h + 2)
      ..cubicTo(w * 0.24, -h * 0.25, w * 0.76, -h * 0.25, w * 0.78, h + 2);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = _peach,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = _ember.first.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Faint diagonal weave pattern behind the basket items.
class _WeavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _peach.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    const gap = 16.0;
    for (double x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
