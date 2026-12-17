import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import '../../../booking/presentation/pages/booking_details_page.dart';
import '../../../activities/data/bookings_api.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/payment_cubit.dart';
import '../../di/payments_injection.dart' as payments_di;
import '../../../offer_products/di/offer_products_injection.dart' as offer_di;
import '../../../../core/routes/app_route_generator.dart';
import '../../../offer_products/domain/usecases/get_offer_booking_details_usecase.dart';
import '../../../offer_products/data/models/offer_booking_model.dart';
import '../../../offer_products/presentation/utils/offer_addons_display.dart';

import '../../../auth/presentation/cubit/auth_cubit.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

String _money(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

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

class PaymentSuccessPage extends StatefulWidget {
  final String paymentId;
  final String? bookingId;
  final String? tripRequestId;
  final String? eventRequestId;
  final String? subscriptionPurchaseId;
  final String? offerBookingId;

  const PaymentSuccessPage({
    super.key,
    required this.paymentId,
    this.bookingId,
    this.tripRequestId,
    this.eventRequestId,
    this.subscriptionPurchaseId,
    this.offerBookingId,
  });

  @override
  State<PaymentSuccessPage> createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends State<PaymentSuccessPage> {
  String? _bookingId;
  String? _tripRequestId;
  String? _eventRequestId;
  String? _subscriptionPurchaseId;
  String? _offerBookingId;
  bool _isLoading = true;
  String? _error;
  bool _isSuccess = false;
  bool _handledPaymentSuccess = false;
  late final PaymentCubit _paymentCubit;
  OfferBookingModel? _offerBooking;
  bool _isOfferLoading = false;

  static String? _normalizeId(String? value) {
    if (value == null) return null;
    final t = value.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _finalizePaymentSuccess(PaymentSuccess state) async {
    if (_handledPaymentSuccess) return;
    _handledPaymentSuccess = true;

    try {
      context.read<AuthCubit>().refreshProfileSilent();
    } catch (_) {}

    var booking = _normalizeId(_bookingId);
    var trip =
        _normalizeId(_tripRequestId) ??
        _normalizeId(state.result.tripRequestId);
    var eventReq =
        _normalizeId(_eventRequestId) ??
        _normalizeId(state.result.eventRequestId);
    var sub = _normalizeId(_subscriptionPurchaseId);
    var offer = _normalizeId(_offerBookingId);

    if (booking == null &&
        trip == null &&
        eventReq == null &&
        sub == null &&
        offer == null) {
      await _getPaymentDetails();
      if (!mounted) return;
      booking = _normalizeId(_bookingId);
      trip = _normalizeId(_tripRequestId);
      eventReq = _normalizeId(_eventRequestId);
      sub = _normalizeId(_subscriptionPurchaseId);
      offer = _normalizeId(_offerBookingId);
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isSuccess = true;
      _bookingId = booking;
      _tripRequestId = trip;
      _eventRequestId = eventReq;
      _subscriptionPurchaseId = sub;
      _offerBookingId = offer;
    });

    if (offer != null) {
      _fetchOfferDetails(offer);
    }
  }

  Future<void> _fetchOfferDetails(String offerId) async {
    setState(() => _isOfferLoading = true);
    try {
      final b = await payments_di.sl<GetOfferBookingDetailsUseCase>()(offerId);
      if (mounted) {
        setState(() {
          _offerBooking = b;
          _isOfferLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isOfferLoading = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _initializePayment();
  }

  Future<void> _initializePayment() async {
    try {
      payments_di.initPayments();
      try {
        offer_di.initOfferProducts();
      } catch (_) {}
      _paymentCubit = payments_di.sl<PaymentCubit>();
      _paymentCubit.resetForFreshStatusCheck();

      // Use IDs from widget if provided, otherwise fetch
      _bookingId = _normalizeId(widget.bookingId);
      _tripRequestId = _normalizeId(widget.tripRequestId);
      _eventRequestId = _normalizeId(widget.eventRequestId);
      _subscriptionPurchaseId = _normalizeId(widget.subscriptionPurchaseId);
      _offerBookingId = _normalizeId(widget.offerBookingId);

      if (_bookingId == null &&
          _tripRequestId == null &&
          _eventRequestId == null &&
          _subscriptionPurchaseId == null &&
          _offerBookingId == null) {
        await _getPaymentDetails();
      }

      final paymentId = _normalizeId(widget.paymentId);
      if (paymentId == null) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _error = 'payment_info_not_found'.tr();
        });
        return;
      }

      // التحقق من نوع الدفع واستدعاء checkPaymentStatus بالمعرف المناسب
      if (_bookingId != null && mounted) {
        _paymentCubit.checkPaymentStatus(
          bookingId: _bookingId!,
          paymentId: paymentId,
        );
      } else if (_tripRequestId != null && mounted) {
        _paymentCubit.checkPaymentStatus(
          tripRequestId: _tripRequestId!,
          paymentId: paymentId,
        );
      } else if (_eventRequestId != null && mounted) {
        _paymentCubit.checkPaymentStatus(
          eventRequestId: _eventRequestId!,
          paymentId: paymentId,
        );
      } else if (_subscriptionPurchaseId != null && mounted) {
        _paymentCubit.checkPaymentStatus(
          subscriptionPurchaseId: _subscriptionPurchaseId!,
          paymentId: paymentId,
        );
      } else if (_offerBookingId != null && mounted) {
        _paymentCubit.checkPaymentStatus(
          offerBookingId: _offerBookingId!,
          paymentId: paymentId,
        );
      } else {
        if (!mounted) return;
        // Pay-first / delayed linking: backend can confirm using paymentId only.
        _paymentCubit.checkPaymentStatus(paymentId: paymentId);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'payment_info_load_error'.tr(args: [e.toString()]);
      });
    }
  }

  Future<void> _getPaymentDetails() async {
    try {
      final dio = DioClient.instance;
      final response = await dio.get(
        '${ApiConstants.baseUrl}/payments/${widget.paymentId}',
      );

      final dynamic responseData = response.data;
      final Map<String, dynamic> data = responseData is Map<String, dynamic>
          ? (responseData['data'] is Map<String, dynamic>
                ? responseData['data'] as Map<String, dynamic>
                : responseData)
          : <String, dynamic>{};

      final bookingId = data['bookingId']?.toString();
      final tripRequestId = data['tripRequestId']?.toString();
      final eventRequestId = data['eventRequestId']?.toString();
      final subscriptionPurchaseId = data['subscriptionPurchaseId']?.toString();
      final offerBookingId = data['offerBookingId']?.toString();

      setState(() {
        _bookingId = _normalizeId(bookingId);
        _tripRequestId = _normalizeId(tripRequestId);
        _eventRequestId = _normalizeId(eventRequestId);
        _subscriptionPurchaseId = _normalizeId(subscriptionPurchaseId);
        _offerBookingId = _normalizeId(offerBookingId);
      });
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _paymentCubit,
      child: BlocConsumer<PaymentCubit, PaymentState>(
        listener: (context, state) {
          if (state is PaymentSuccess) {
            Future.microtask(() => _finalizePaymentSuccess(state));
          } else if (state is PaymentFailure) {
            setState(() {
              _isLoading = false;
              _error = state.message;
            });
          }
        },
        builder: (context, state) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: _cream,
              body: SafeArea(child: _buildBody(context)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                  width: 110,
                  height: 110,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  child: const Text('💳', style: TextStyle(fontSize: 50)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.94, 0.94),
                  end: const Offset(1.04, 1.04),
                  duration: 700.ms,
                ),
            const SizedBox(height: 24),
            Text(
              'verifying_payment'.tr(),
              textAlign: TextAlign.center,
              style: _txt(16, FontWeight.w800),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 140,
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

    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 110,
                height: 110,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.red.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: const Text('😕', style: TextStyle(fontSize: 54)),
              ).animate().shake(hz: 4, duration: 500.ms, rotation: 0.06),
              const SizedBox(height: 22),
              Text(
                'payment_failed_title'.tr(),
                textAlign: TextAlign.center,
                style: _txt(22, FontWeight.w900, color: _ember.last),
              ),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: _txt(14, FontWeight.w600, color: _brown, height: 1.6),
              ),
              const SizedBox(height: 28),
              _ActionButton(
                emoji: '↩️',
                label: 'back'.tr(),
                filled: true,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    }

    if (_isSuccess) {
      final actions = <Widget>[
        if (_bookingId != null)
          _ActionButton(
            emoji: '📅',
            label: 'view_booking'.tr(),
            filled: true,
            onTap: _navigateToBookingDetails,
          ),
        if (_subscriptionPurchaseId != null)
          _ActionButton(
            emoji: '⭐',
            label: 'subscription_details'.tr(),
            filled: true,
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.subscriptionDetails,
              arguments: {'purchaseId': _subscriptionPurchaseId!},
            ),
          ),
        if (_offerBookingId != null)
          _ActionButton(
            emoji: '🎟️',
            label: 'offer_booking_details'.tr(),
            filled: true,
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.offerBookingDetails,
              arguments: {'bookingId': _offerBookingId!},
            ),
          ),
        if (_tripRequestId != null)
          _ActionButton(
            emoji: '🚌',
            label: 'school_trips'.tr(),
            filled: true,
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.schoolTripsDetails,
              arguments: {'requestId': _tripRequestId},
            ),
          ),
        if (_eventRequestId != null)
          _ActionButton(
            emoji: '🎈',
            label: 'view_event_request'.tr(),
            filled: true,
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.eventRequestDetails,
              arguments: {'requestId': _eventRequestId!},
            ),
          ),
        _ActionButton(
          emoji: '🏠',
          label: 'back_to_home'.tr(),
          filled: false,
          onTap: () {
            // Navigate to Home and remove all previous routes
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil(AppRoutes.main, (route) => false);
          },
        ),
      ];

      return Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _Medal()),
                  const SizedBox(height: 26),
                  Text(
                        'payment_success_title'.tr(),
                        textAlign: TextAlign.center,
                        style: _txt(24, FontWeight.w900, height: 1.3),
                      )
                      .animate()
                      .fadeIn(delay: 350.ms, duration: 300.ms)
                      .slideY(begin: 0.3, end: 0),
                  const SizedBox(height: 22),
                  _Slip(
                        paymentId: widget.paymentId,
                        booking: _offerBooking,
                        isLoading: _isOfferLoading,
                      )
                      .animate()
                      .fadeIn(delay: 500.ms, duration: 320.ms)
                      .slideY(begin: 0.25, end: 0),
                  const SizedBox(height: 26),
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    actions[i]
                        .animate()
                        .fadeIn(delay: (650 + 80 * i).ms, duration: 260.ms)
                        .slideY(begin: 0.3, end: 0),
                  ],
                ],
              ),
            ),
          ),
          const Positioned.fill(child: IgnorePointer(child: _ConfettiBurst())),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _navigateToBookingDetails() async {
    if (_bookingId == null) return;

    try {
      final updatedBooking = await BookingsApi().getBookingById(_bookingId!);

      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BookingDetailsPage(booking: updatedBooking),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('failed_load_booking_details'.tr()),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }
}

/// Big gold-rimmed medal with a green check and two ember ribbon tails.
class _Medal extends StatelessWidget {
  const _Medal();

  @override
  Widget build(BuildContext context) {
    Widget ribbon(double angle) => Transform.rotate(
      angle: angle,
      alignment: Alignment.topCenter,
      child: ClipPath(
        clipper: _RibbonTailClipper(),
        child: Container(
          width: 34,
          height: 64,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _ember,
            ),
          ),
        ),
      ),
    );

    return SizedBox(
          width: 170,
          height: 196,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(top: 120, left: 46, child: ribbon(0.28)),
              Positioned(top: 120, right: 46, child: ribbon(-0.28)),
              SizedBox(
                width: 158,
                height: 158,
                child: CustomPaint(
                  painter: _RosettePainter(),
                  child: Center(
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF45C27A), _green],
                        ),
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child:
                          const Icon(
                            Icons.check_rounded,
                            size: 64,
                            color: Colors.white,
                          ).animate().scale(
                            begin: const Offset(0, 0),
                            end: const Offset(1, 1),
                            delay: 300.ms,
                            duration: 420.ms,
                            curve: Curves.elasticOut,
                          ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        )
        .animate()
        .scale(
          begin: const Offset(0.3, 0.3),
          end: const Offset(1, 1),
          duration: 700.ms,
          curve: Curves.elasticOut,
        )
        .then(delay: 400.ms)
        .shimmer(duration: 1200.ms, color: Colors.white.withValues(alpha: 0.6));
  }
}

/// Scalloped sun-gold rim behind the medal face.
class _RosettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const bumps = 22;
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final path = Path();
    for (var i = 0; i <= bumps * 8; i++) {
      final a = i / (bumps * 8) * 2 * math.pi;
      final r = outer - 5 + 5 * math.cos(a * bumps);
      final p = c + Offset(r * math.cos(a), r * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawShadow(path, _brown, 8, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE08A), _sun, Color(0xFFFF9F1C)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ribbon tail with a V notch cut into its bottom.
class _RibbonTailClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height - 14)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// The purchase summary as a small slip held on by a strip of tape.
class _Slip extends StatelessWidget {
  const _Slip({
    required this.paymentId,
    required this.booking,
    required this.isLoading,
  });

  final String paymentId;
  final OfferBookingModel? booking;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final shortId = paymentId.length > 8
        ? '${paymentId.substring(0, 8)}...'
        : paymentId;
    final b = booking;

    return Transform.rotate(
      angle: -0.015,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _peach, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: _brown.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'transaction_id'.tr(),
                      style: _txt(12.5, FontWeight.w700, color: _brown),
                    ),
                    const Spacer(),
                    Text(
                      '#$shortId',
                      textDirection: TextDirection.ltr,
                      style: _txt(
                        13,
                        FontWeight.w900,
                      ).copyWith(letterSpacing: 1.2),
                    ),
                  ],
                ),
                if (b != null) ...[
                  const _SlipRule(),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _peach,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          '🎟️',
                          style: TextStyle(fontSize: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.title,
                              style: _txt(15, FontWeight.w900, height: 1.3),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'offer_successful_purchased'.tr(),
                              style: _txt(12, FontWeight.w700, color: _green),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ..._addOnLines(b),
                ] else if (isLoading) ...[
                  const _SlipRule(),
                  Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: _ember.last,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Washi tape strip holding the slip.
          Transform.rotate(
            angle: 0.05,
            child: Container(
              width: 86,
              height: 22,
              decoration: BoxDecoration(
                color: _sun.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _addOnLines(OfferBookingModel b) {
    final rows = effectiveBookingAddOnRows(b);
    if (rows.isEmpty) return const [];
    final cur = b.offerSnapshot['currency']?.toString() ?? 'SAR';
    return [
      const _SlipRule(),
      Text('add_ons'.tr(), style: _txt(12.5, FontWeight.w800, color: _brown)),
      const SizedBox(height: 6),
      for (final m in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('✨', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  offerAddOnLineLabel(m),
                  style: _txt(13, FontWeight.w700, height: 1.35),
                ),
              ),
              if (offerAddOnLineTotal(m) > 0)
                Text(
                  '${_money(offerAddOnLineTotal(m))} $cur',
                  style: _txt(12.5, FontWeight.w800, color: _ember.last),
                ),
            ],
          ),
        ),
    ];
  }
}

class _SlipRule extends StatelessWidget {
  const _SlipRule();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = (c.maxWidth / 10).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              n,
              (_) => Container(width: 5, height: 1.5, color: _peach),
            ),
          );
        },
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.emoji,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: _ember) : null,
          color: filled ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: filled ? null : Border.all(color: _peach, width: 1.5),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.24),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 17)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _txt(
                  15,
                  FontWeight.w900,
                  color: filled ? Colors.white : _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One-shot confetti burst fired from behind the medal.
class _ConfettiBurst extends StatefulWidget {
  const _ConfettiBurst();

  @override
  State<_ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<_ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_c.value)),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static const _colors = [
    Color(0xFFFF8A00),
    Color(0xFFE10000),
    _sun,
    _green,
    Color(0xFF4FA3FF),
    Color(0xFFFF6FA5),
  ];

  static final _pieces = List.generate(60, (i) {
    final r = math.Random(i * 31 + 7);
    return (
      angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.5,
      speed: 260 + r.nextDouble() * 320,
      spin: (r.nextDouble() - 0.5) * 18,
      size: 5 + r.nextDouble() * 6,
      round: i % 3 == 0,
      color: _colors[i % _colors.length],
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    // Burst origin sits roughly where the medal is drawn.
    final origin = Offset(size.width / 2, size.height * 0.28);
    const gravity = 620.0;
    final s = t * 1.6;
    final fade = t < 0.65 ? 1.0 : (1 - (t - 0.65) / 0.35);
    for (final p in _pieces) {
      final pos =
          origin +
          Offset(
            math.cos(p.angle) * p.speed * s,
            math.sin(p.angle) * p.speed * s + 0.5 * gravity * s * s,
          );
      final paint = Paint()
        ..color = p.color.withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * t);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.6,
              height: p.size * 0.7,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
