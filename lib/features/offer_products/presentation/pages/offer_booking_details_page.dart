import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:iconsax/iconsax.dart';
import '../../../auth/di/auth_injection.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../domain/usecases/get_offer_booking_details_usecase.dart';
import '../../domain/usecases/get_offer_booking_tickets_usecase.dart';
import '../../data/models/offer_booking_model.dart';
import '../../data/models/offer_ticket_model.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import 'offer_moyasar_payment_page.dart';
import 'offer_ticket_page.dart';
import '../../../booking/data/datasources/einvoice_api.dart';
import '../../../booking/presentation/widgets/einvoice_card.dart';
import '../utils/offer_addons_display.dart';

// The booking is a coupon booklet: an ember cover, then every ticket and
// add-on as a perforated coupon with a tear-off stub.

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);
const _amber = Color(0xFFB07800);

String _money(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

class OfferBookingDetailsPage extends StatefulWidget {
  final String bookingId;

  const OfferBookingDetailsPage({super.key, required this.bookingId});

  @override
  State<OfferBookingDetailsPage> createState() =>
      _OfferBookingDetailsPageState();
}

class _OfferBookingDetailsPageState extends State<OfferBookingDetailsPage> {
  OfferBookingModel? _booking;
  List<OfferTicketModel> _tickets = [];
  bool _loading = true;
  String? _error;

  /// The ticket to open from the card / QR shortcut.
  ///
  /// Each ticket of a multi-ticket booking is scanned on its own, so the first
  /// ticket in the list is often already used while its siblings are still
  /// usable. Prefer the first one the customer can actually present.
  OfferTicketModel? get _presentableTicket {
    if (_tickets.isEmpty) return null;
    for (final t in _tickets) {
      final status = t.status.toLowerCase();
      if (status == 'valid' || status == 'in_use') return t;
    }
    return _tickets.first;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await sl<GetOfferBookingDetailsUseCase>()(widget.bookingId);
      final t = await sl<GetOfferBookingTicketsUseCase>()(widget.bookingId);
      setState(() {
        _booking = b;
        _tickets = t;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: payments_di.sl<PaymentCubit>(),
      child: BlocListener<PaymentCubit, PaymentState>(
        listener: (context, state) {
          if (state is PaymentSuccess) {
            _load();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('payment_success'.tr()),
                  backgroundColor: _green,
                ),
              );
            }
          } else if (state is PaymentIntentCreated) {
            final redirect = state.intent.redirectUrl;
            if (redirect == null || redirect.isEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                if (!context.mounted || _booking == null) return;
                final paid = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => OfferMoyasarPaymentPage(
                      offerBookingId: widget.bookingId,
                      paymentId: state.intent.paymentId,
                      amount: state.intent.amount ?? _booking!.totalPrice,
                    ),
                  ),
                );
                if (!context.mounted) return;
                if (paid == true) {
                  await _load();
                }
              });
            }
          } else if (state is PaymentFailure) {
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message)));
            }
          }
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Scaffold(
            backgroundColor: _cream,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const _TopBar(),
                  Expanded(
                    child: _loading
                        ? Center(
                            child: CircularProgressIndicator(
                              color: _ember.last,
                            ),
                          )
                        : _error != null
                        ? _buildError()
                        : _booking == null
                        ? const SizedBox.shrink()
                        : _buildContent(),
                  ),
                ],
              ),
            ),
            bottomNavigationBar:
                _booking != null && _bookingNeedsPayment(_booking!)
                ? _buildBottomBar()
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 60),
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
                  child: const Text('🎫', style: TextStyle(fontSize: 42)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.03, end: 0.03, duration: 1100.ms),
            const SizedBox(height: 18),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                color: _brown,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: _load,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Iconsax.refresh, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      'retry'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final b = _booking!;
    final presentable = _presentableTicket;
    final hasQr = _tickets.any((t) => t.qrData?.isNotEmpty == true);

    return RefreshIndicator(
      onRefresh: _load,
      color: _ember.last,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BookletCover(
              booking: b,
              ticketCount: _tickets.length,
              statusColor: _getStatusColor(b.status),
              onOpen: presentable == null
                  ? null
                  : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OfferTicketPage(ticket: presentable),
                        ),
                      );
                    },
              onCopyId: () {
                HapticFeedback.selectionClick();
                Clipboard.setData(ClipboardData(text: b.id));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('id_copied'.tr())));
              },
              onQr: hasQr
                  ? () {
                      HapticFeedback.lightImpact();
                      _showQrDialog(context);
                    }
                  : null,
            ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.06, end: 0),
            const SizedBox(height: 14),
            _buildPaymentStatusCard(b),
            const SizedBox(height: 22),
            if (_tickets.isNotEmpty) ...[
              _buildTicketsSection(),
              const SizedBox(height: 22),
            ],
            _buildSelectedAddOnsCard(b),
            const SizedBox(height: 22),
            _buildPriceBreakdownCard(b),
            if (_isPaid(b)) ...[
              const SizedBox(height: 22),
              _PlayfulCards(
                child: EInvoiceCard(
                  recordId: b.id,
                  source: EInvoiceSource.offerBooking,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _readOfferAddOnDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  int _readOfferAddOnInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  Widget _buildSelectedAddOnsCard(OfferBookingModel b) {
    final currency = (b.offerSnapshot['currency']?.toString() ?? 'SAR').tr();
    final rows = effectiveBookingAddOnRows(b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTag(
          emoji: '🧩',
          title: 'add_ons'.tr(),
          count: rows.isEmpty ? null : rows.length,
        ),
        if (rows.isEmpty)
          _Coupon(
            dashed: true,
            stubColor: _peach,
            stub: const Text('🫙', style: TextStyle(fontSize: 26)),
            body: Text(
              'no_addons_selected'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13.5,
                color: _brown,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          )
        else
          ...rows.asMap().entries.map((e) {
            final m = e.value;
            final name = (m['name'] ?? m['title'] ?? '').toString().trim();
            final qty = _readOfferAddOnInt(m['quantity']);
            final price = _readOfferAddOnDouble(m['price']);
            final lineTotal = price * qty;
            final isLast = e.key == rows.length - 1;

            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child:
                  _Coupon(
                        stubColor: _sun,
                        stub: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🧩', style: TextStyle(fontSize: 18)),
                            Text(
                              '×$qty',
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                          ],
                        ),
                        body: Row(
                          children: [
                            Expanded(
                              child: Text(
                                name.isEmpty ? '—' : name,
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${_money(lineTotal)} $currency',
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: _ember.last,
                              ),
                            ),
                          ],
                        ),
                      )
                      .animate(delay: (50 * (e.key % 8)).ms)
                      .fadeIn(duration: 260.ms)
                      .slideY(begin: 0.12, end: 0),
            );
          }),
      ],
    );
  }

  Widget _buildPaymentStatusCard(OfferBookingModel b) {
    final paid = _isPaid(b);
    final color = paid ? _green : _amber;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        children: [
          Text(paid ? '✅' : '⏳', style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Text(
            'payment_status'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13.5,
              color: _brown,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              b.paymentStatus.tr(),
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 12.5,
                color: color,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceBreakdownCard(OfferBookingModel b) {
    final currency = (b.offerSnapshot['currency']?.toString() ?? 'SAR').tr();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTag(emoji: '🧮', title: 'billing_details'.tr()),
        // The total sits on the stub, the lines on the coupon body.
        _Coupon(
          stubWidth: 104,
          stubGradient: _ember,
          stub: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'total'.tr(),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              FittedBox(
                child: Text(
                  _money(b.totalPrice),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
              ),
              Text(
                currency,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: _sun,
                ),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildPriceRow(
                'subscription_base_price'.tr(),
                '${_money(b.subtotal)} $currency',
              ),
              if (b.addonsTotal > 0)
                _buildPriceRow(
                  'add_ons'.tr(),
                  '${_money(b.addonsTotal)} $currency',
                ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Divider(height: 1, thickness: 1, color: _peach),
              ),
              _buildPriceRow(
                'total'.tr(),
                '${_money(b.totalPrice)} $currency',
                bold: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                color: bold ? _ink : _brown,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: bold ? 15 : 13,
              color: bold ? _ember.last : _ink,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTag(emoji: '🎫', title: 'tickets'.tr(), count: _tickets.length),
        ...List.generate(_tickets.length, (i) {
          final t = _tickets[i];
          final ticketStatusColor = _getTicketStatusColor(t.status);

          return Padding(
            padding: EdgeInsets.only(bottom: i < _tickets.length - 1 ? 10 : 0),
            child:
                _Coupon(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OfferTicketPage(ticket: t),
                        ),
                      ),
                      stubColor: ticketStatusColor,
                      stub: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🎟️', style: TextStyle(fontSize: 20)),
                          Text(
                            '#${i + 1}',
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: ticketStatusColor,
                            ),
                          ),
                        ],
                      ),
                      body: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${'ticket'.tr()} #${i + 1}',
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  t.ticketKind.tr(),
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _brown,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ticketStatusColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    t.status.tr(),
                                    style: TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: ticketStatusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _cream,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _peach, width: 1.5),
                            ),
                            child: Icon(
                              Iconsax.arrow_left_2,
                              size: 16,
                              color: _ember.last,
                              textDirection: Directionality.of(context),
                            ),
                          ),
                        ],
                      ),
                    )
                    .animate(delay: (60 * (i % 8)).ms)
                    .fadeIn(duration: 280.ms)
                    .slideX(begin: 0.06, end: 0),
          );
        }),
      ],
    );
  }

  /// Every ticket of the booking is scanned on its own, so the QR shortcut
  /// pages through all of them (it used to show a single ticket, and customers
  /// with several tickets reported the others as having no QR). Opens on the
  /// first ticket that can still be presented.
  void _showQrDialog(BuildContext context) {
    final tickets = _tickets
        .where((t) => t.qrData?.isNotEmpty == true)
        .toList();
    if (tickets.isEmpty) return;
    final presentable = _presentableTicket;
    var current = presentable == null
        ? 0
        : tickets
              .indexWhere((t) => t.id == presentable.id)
              .clamp(0, tickets.length - 1);
    final pageController = PageController(initialPage: current);

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              final statusColor = _getTicketStatusColor(
                tickets[current].status,
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🎟️', style: TextStyle(fontSize: 30)),
                  const SizedBox(height: 6),
                  Text(
                    tickets.length > 1
                        ? '${'ticket'.tr()} ${current + 1} / ${tickets.length}'
                        : 'my_qr_code'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tickets[current].status.tr(),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: statusColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tickets.length > 1
                        ? 'swipe_for_other_tickets'.tr()
                        : 'use_at_counter'.tr(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _brown,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 236,
                    width: 236,
                    child: PageView.builder(
                      controller: pageController,
                      itemCount: tickets.length,
                      onPageChanged: (i) => setDialogState(() => current = i),
                      itemBuilder: (_, i) => Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: _peach, width: 2),
                        ),
                        child: QrImageView(
                          data: tickets[i].qrData!,
                          version: QrVersions.auto,
                          size: 200,
                        ),
                      ),
                    ),
                  ),
                  if (tickets.length > 1) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        tickets.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == current ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: i == current
                                ? const LinearGradient(colors: _ember)
                                : null,
                            color: i == current ? null : _peach,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: _ember),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'close'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ).whenComplete(pageController.dispose);
  }

  bool _isPaid(OfferBookingModel b) {
    final ps = b.paymentStatus.toLowerCase().trim();
    const paidStates = {
      'paid',
      'completed',
      'success',
      'succeeded',
      'complete',
    };
    return paidStates.contains(ps);
  }

  bool _bookingNeedsPayment(OfferBookingModel b) {
    final st = b.status.toLowerCase();
    if (st.contains('cancel') || st.contains('refund')) return false;
    return !_isPaid(b);
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return _green;
      case 'completed':
        return _brown;
      case 'cancelled':
        return _ember.last;
      default:
        return _amber;
    }
  }

  Color _getTicketStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'valid':
      case 'active':
        return _green;
      case 'used':
      case 'scanned':
        return _brown;
      case 'expired':
        return _ember.last;
      default:
        return _amber;
    }
  }

  Widget _buildBottomBar() {
    final b = _booking!;
    final bottomPad = MediaQuery.of(context).padding.bottom + 14;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
      decoration: const BoxDecoration(
        color: _cream,
        border: Border(top: BorderSide(color: _peach, width: 1.5)),
      ),
      child: BlocBuilder<PaymentCubit, PaymentState>(
        builder: (context, payState) {
          final busy = payState is PaymentLoading;
          final currency = (b.offerSnapshot['currency']?.toString() ?? 'SAR')
              .tr();
          return GestureDetector(
            onTap: busy
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    payments_di.initPayments();
                    context.read<PaymentCubit>().payForOfferBooking(
                      offerBookingId: widget.bookingId,
                      amount: b.totalPrice,
                    );
                  },
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: busy ? 0.7 : 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (busy)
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
                        Iconsax.card_send,
                        size: 20,
                        color: Colors.white,
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'pay_now'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_money(b.totalPrice)} $currency',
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
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────── Top bar ───────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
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
              'offer_booking_details'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('🎫', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1200.ms),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Booklet cover ───────────────────────────────

/// Ember booklet cover with stitched binding along the start edge.
class _BookletCover extends StatelessWidget {
  const _BookletCover({
    required this.booking,
    required this.ticketCount,
    required this.statusColor,
    required this.onOpen,
    required this.onCopyId,
    required this.onQr,
  });

  final OfferBookingModel booking;
  final int ticketCount;
  final Color statusColor;
  final VoidCallback? onOpen;
  final VoidCallback onCopyId;
  final VoidCallback? onQr;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final currency = (b.offerSnapshot['currency']?.toString() ?? 'SAR').tr();
    final shortId = b.id.substring(0, b.id.length > 8 ? 8 : b.id.length);

    return GestureDetector(
      onTap: onOpen,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: _ember,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.25),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Darker binding strip with stitches.
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 22,
              child: Container(
                color: Colors.black.withValues(alpha: 0.12),
                child: CustomPaint(painter: _StitchPainter()),
              ),
            ),
            // Faint coupons fanned behind the title.
            PositionedDirectional(
              end: -18,
              top: -10,
              child: Transform.rotate(
                angle: 0.35,
                child: Text(
                  '🎟️',
                  style: TextStyle(
                    fontSize: 90,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(38, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Image.asset(
                          'assets/imgs/kinetic.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      const Spacer(),
                      Transform.rotate(
                        angle: -0.06,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            b.status.tr(),
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'offer_name_label'.tr(),
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    b.title.isEmpty ? '—' : b.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _money(b.totalPrice),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          currency,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: _sun,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _CoverChip(text: '🎟️ ×$ticketCount ${'tickets'.tr()}'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: onCopyId,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '#$shortId',
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 12,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Iconsax.copy,
                                size: 14,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (onQr != null)
                        GestureDetector(
                          onTap: onQr,
                          child:
                              Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Iconsax.scan_barcode,
                                          size: 16,
                                          color: _ember.last,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'QR',
                                          style: TextStyle(
                                            fontFamily: 'MontserratArabic',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: _ember.last,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                  .animate(
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .scale(
                                    begin: const Offset(1, 1),
                                    end: const Offset(1.06, 1.06),
                                    duration: 900.ms,
                                  ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverChip extends StatelessWidget {
  const _CoverChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// White running stitches down the booklet binding.
class _StitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final x = size.width / 2;
    for (double y = 12; y < size.height - 8; y += 14) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 7), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────── Coupons ───────────────────────────────

class _SectionTag extends StatelessWidget {
  const _SectionTag({required this.emoji, required this.title, this.count});

  final String emoji;
  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 10),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          if (count != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: Text(
                '$count',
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
    );
  }
}

/// A perforated coupon: tear-off stub at the start, dashed perforation with
/// two notches, and the coupon body.
class _Coupon extends StatelessWidget {
  const _Coupon({
    required this.stub,
    required this.body,
    this.stubColor,
    this.stubGradient,
    this.stubWidth = 76,
    this.onTap,
    this.dashed = false,
  });

  final Widget stub;
  final Widget body;
  final Color? stubColor;
  final List<Color>? stubGradient;
  final double stubWidth;
  final VoidCallback? onTap;

  /// Outline-only coupon used for empty placeholders.
  final bool dashed;

  static const _notch = 9.0;

  @override
  Widget build(BuildContext context) {
    final tint = stubColor ?? _peach;

    final card = Container(
      decoration: BoxDecoration(
        color: dashed ? Colors.white.withValues(alpha: 0.6) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: dashed
            ? null
            : [
                BoxShadow(
                  color: _brown.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: stubWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: stubGradient == null
                        ? tint.withValues(alpha: 0.16)
                        : null,
                    gradient: stubGradient == null
                        ? null
                        : LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: stubGradient!,
                          ),
                  ),
                  alignment: Alignment.center,
                  child: stub,
                ),
                SizedBox(
                  width: 2,
                  child: CustomPaint(
                    painter: _PerforationPainter(
                      color: _peach,
                      inset: _notch + 2,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: body,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Notches bitten out at both ends of the perforation.
          for (final top in [true, false])
            PositionedDirectional(
              start: stubWidth + 1 - _notch,
              top: top ? -_notch : null,
              bottom: top ? null : -_notch,
              child: Container(
                width: _notch * 2,
                height: _notch * 2,
                decoration: BoxDecoration(
                  color: _cream,
                  shape: BoxShape.circle,
                  border: Border.all(color: _peach, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: card,
    );
  }
}

class _PerforationPainter extends CustomPainter {
  _PerforationPainter({required this.color, required this.inset});

  final Color color;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width
      ..strokeCap = StrokeCap.round;
    final x = size.width / 2;
    for (double y = inset; y < size.height - inset; y += 9) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 4), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter old) =>
      old.color != color || old.inset != inset;
}

/// Gives the shared e-invoice Material card the page's look without
/// touching that widget.
class _PlayfulCards extends StatelessWidget {
  const _PlayfulCards({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: _peach, width: 1.5),
          ),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: _ember.last),
        textTheme: theme.textTheme.apply(
          fontFamily: 'MontserratArabic',
          bodyColor: _ink,
          displayColor: _ink,
        ),
      ),
      child: child,
    );
  }
}
