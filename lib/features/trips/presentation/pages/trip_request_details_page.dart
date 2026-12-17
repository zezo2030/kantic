import 'dart:convert';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';

import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../tickets/data/datasources/tickets_remote_datasource.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/share_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../booking/presentation/widgets/modern_ticket_widget.dart';
import '../../../booking/data/datasources/einvoice_api.dart';
import '../../../booking/presentation/widgets/einvoice_card.dart';
import '../../di/trips_injection.dart' as trips_di;
import '../../domain/entities/school_trip_request_entity.dart';
import '../../domain/entities/trip_request_status.dart';
import '../cubit/trip_request_details_cubit.dart';
import '../cubit/trip_request_details_state.dart';
import '../widgets/trip_request_card.dart' show formatTripTime;
import 'trip_request_moyasar_payment_page.dart';
import '../../../payments/presentation/pages/samsung_pay_payment_page.dart';
import '../../../payments/presentation/services/samsung_pay_bridge.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);
const _red = Color(0xFFD7263D);
const _amber = Color(0xFFE09A00);

double _tripTicketsSubtotalForPay(SchoolTripRequestEntity request) {
  final perStudent =
      request.pricePerStudent ??
      ((request.quotedPrice ?? 0) /
          (request.studentsCount == 0 ? 1 : request.studentsCount));
  return perStudent * request.studentsCount;
}

double _tripAddOnsSubtotalForPay(SchoolTripRequestEntity request) =>
    request.addOns.fold<double>(0, (s, a) => s + a.price * a.quantity);

double _tripGrandTotalForPay(SchoolTripRequestEntity request) =>
    request.totalPrice ??
    request.quotedPrice ??
    (_tripTicketsSubtotalForPay(request) + _tripAddOnsSubtotalForPay(request));

double _tripDepositForPay(SchoolTripRequestEntity request) =>
    request.depositAmount ?? (_tripGrandTotalForPay(request) * 0.2);

/// المتبقي بعد العربون (يُعرض في التفاصيل؛ يُسدد في الفرع بعد دفع العربون من التطبيق).
double tripRemainingBalanceSar(SchoolTripRequestEntity request) {
  final grand = _tripGrandTotalForPay(request);
  final deposit = _tripDepositForPay(request);
  if (request.status == TripRequestStatus.depositPaid) {
    if (request.remainingAmount != null && request.remainingAmount! >= 0) {
      return request.remainingAmount!;
    }
    final paid = request.amountPaid ?? deposit;
    final left = grand - paid;
    return left > 0 ? left : 0;
  }
  if (request.paymentOption == 'deposit' || request.depositAmount != null) {
    final left = grand - deposit;
    return left > 0 ? left : 0;
  }
  return 0;
}

/// المبلغ القابل للدفع داخل التطبيق (بعد دفع العربون يُكمّل المتبقي في الفرع فقط).
double tripPayableAmountSar(SchoolTripRequestEntity request) {
  if (request.status == TripRequestStatus.depositPaid) {
    return 0;
  }
  final grand = _tripGrandTotalForPay(request);
  if (request.paymentOption == 'deposit') {
    return _tripDepositForPay(request);
  }
  return grand;
}

String tripPayableAmountLabel(SchoolTripRequestEntity request) {
  if ((request.status == TripRequestStatus.approved ||
          request.status == TripRequestStatus.invoiced) &&
      request.paymentOption == 'deposit') {
    return 'trip_deposit'.tr();
  }
  return 'total_amount'.tr();
}

/// Paid-ish states that unlock tickets and the e-invoice.
bool _hasTickets(TripRequestStatus s) =>
    s == TripRequestStatus.paid ||
    s == TripRequestStatus.completed ||
    s == TripRequestStatus.depositPaid;

String _formatCurrency(double value) {
  if (value % 1 == 0) return value.toInt().toString();
  return value.toStringAsFixed(2);
}

String _statusLabel(TripRequestStatus status) {
  switch (status) {
    case TripRequestStatus.pending:
      return tr('status_pending');
    case TripRequestStatus.underReview:
      return tr('status_under_review');
    case TripRequestStatus.approved:
      return tr('trip_status_ready_for_payment');
    case TripRequestStatus.depositPaid:
      return tr('status_deposit_paid');
    case TripRequestStatus.rejected:
      return tr('status_rejected');
    case TripRequestStatus.invoiced:
      return tr('status_invoiced');
    case TripRequestStatus.paid:
      return tr('status_paid');
    case TripRequestStatus.completed:
      return tr('status_completed');
    case TripRequestStatus.cancelled:
      return tr('status_cancelled');
    case TripRequestStatus.unknown:
      return tr('status_unknown');
  }
}

Color _statusColor(TripRequestStatus status) {
  switch (status) {
    case TripRequestStatus.rejected:
      return _red;
    case TripRequestStatus.cancelled:
      return _brown;
    case TripRequestStatus.paid:
    case TripRequestStatus.completed:
    case TripRequestStatus.depositPaid:
      return _green;
    case TripRequestStatus.approved:
    case TripRequestStatus.invoiced:
      return _ember.last;
    default:
      return _amber;
  }
}

const _titleStyle = TextStyle(
  fontFamily: 'MontserratArabic',
  fontSize: 17,
  fontWeight: FontWeight.w900,
  color: _ink,
);

class TripRequestDetailsPage extends StatefulWidget {
  const TripRequestDetailsPage({
    super.key,
    required this.requestId,
    this.initialRequest,
  });

  final String requestId;
  final SchoolTripRequestEntity? initialRequest;

  @override
  State<TripRequestDetailsPage> createState() => _TripRequestDetailsPageState();
}

class _TripRequestDetailsPageState extends State<TripRequestDetailsPage> {
  late final TripRequestDetailsCubit _cubit;
  List<Map<String, dynamic>> _tickets = [];
  bool _loadingTickets = false;
  String? _lastLoadedRequestId;
  bool _supportsSamsungPay = false;

  @override
  void initState() {
    super.initState();
    _cubit = trips_di.sl<TripRequestDetailsCubit>();
    _cubit.load(widget.requestId, optimisticRequest: widget.initialRequest);
    _loadSamsungPayAvailability();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadSamsungPayAvailability() async {
    final supported = await SamsungPayBridge.isAvailable();
    if (!mounted) {
      return;
    }
    setState(() {
      _supportsSamsungPay = supported;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _cream,
          body: SafeArea(
            bottom: false,
            child:
                BlocConsumer<TripRequestDetailsCubit, TripRequestDetailsState>(
                  listener: (context, state) {
                    if (state.errorMessage != null) {
                      _showSnackBar(
                        context,
                        state.errorMessage!,
                        isError: true,
                      );
                    } else if (state.successMessage != null) {
                      _showSnackBar(context, state.successMessage!);
                    }
                  },
                  builder: (context, state) {
                    final topBar = _TopBar(
                      onRefresh: () => _cubit.load(widget.requestId),
                    );

                    if (state.isLoading && !state.hasData) {
                      return Column(
                        children: [
                          topBar,
                          const Expanded(child: _BusLoader()),
                        ],
                      );
                    }

                    final request = state.request;
                    if (request == null) {
                      return Column(
                        children: [
                          topBar,
                          Expanded(
                            child: _NotFound(
                              onRetry: () => _cubit.load(widget.requestId),
                            ),
                          ),
                        ],
                      );
                    }

                    if (_hasTickets(request.status) &&
                        !_loadingTickets &&
                        _lastLoadedRequestId != request.id) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _lastLoadedRequestId != request.id) {
                          _loadTickets(context, request.id);
                        }
                      });
                    }

                    Widget enter(Widget child, int i) => child
                        .animate(delay: (80 * i).ms)
                        .fadeIn(duration: 320.ms)
                        .slideY(begin: 0.08, end: 0);

                    return RefreshIndicator(
                      color: _ember.last,
                      onRefresh: () => _cubit.load(widget.requestId),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(child: topBar),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                enter(_DepartureBoard(request: request), 0),
                                const SizedBox(height: 18),
                                enter(_RouteStops(request: request), 1),
                                const SizedBox(height: 18),
                                enter(_BoardingInfo(request: request), 2),
                                const SizedBox(height: 18),
                                if (_hasTickets(request.status))
                                  EInvoiceCard(
                                    recordId: request.id,
                                    source: EInvoiceSource.trip,
                                  ),
                                if (request.addOns.isNotEmpty) ...[
                                  enter(_CargoSection(request: request), 3),
                                  const SizedBox(height: 18),
                                ],
                                if (_hasTickets(request.status)) ...[
                                  _TicketsSection(
                                    request: request,
                                    tickets: _tickets,
                                    loadingTickets: _loadingTickets,
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                _ActionsSection(
                                  request: request,
                                  isSubmitting: state.isSubmitting,
                                  supportsSamsungPay: _supportsSamsungPay,
                                  onCancel: () =>
                                      _showCancelConfirmation(context),
                                  onAfterSuccessfulPayment: () async =>
                                      _cubit.load(widget.requestId),
                                ),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }

  void _showSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Text(isError ? '⚠️' : '✅', style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? _red : _green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _loadTickets(BuildContext context, String tripRequestId) async {
    if (_loadingTickets || _lastLoadedRequestId == tripRequestId) return;
    setState(() {
      _loadingTickets = true;
      _lastLoadedRequestId = tripRequestId;
    });
    try {
      final tickets = await _cubit.getTripTickets(tripRequestId);
      if (mounted) {
        setState(() {
          _tickets = tickets;
          _loadingTickets = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingTickets = false);
      }
    }
  }

  void _showCancelConfirmation(BuildContext context) {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (dialogContext) => _PlayfulDialog(
        emoji: '🛑',
        title: 'cancel_trip_request_title'.tr(),
        body: Text(
          'cancel_trip_request_confirm'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _brown,
            height: 1.6,
          ),
        ),
        actions: [
          Expanded(
            child: _PillButton(
              label: 'no'.tr(),
              onTap: () => Navigator.pop(dialogContext),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _PillButton(
              label: 'yes_cancel'.tr(),
              color: _red,
              onTap: () {
                Navigator.pop(dialogContext);
                _cubit.cancelRequest(widget.requestId);
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// Chrome
// ---------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        children: [
          _SquareButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'trip_request_details_title'.tr(),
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
          const SizedBox(width: 8),
          _SquareButton(icon: Iconsax.refresh, onTap: onRefresh),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _peach, width: 1.5),
        ),
        child: Icon(icon, color: _ink, size: 20),
      ),
    );
  }
}

/// Small section heading: emoji + heavy title (+ optional trailing chip).
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.emoji, required this.title, this.chip});

  final String emoji;
  final String title;
  final String? chip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: _titleStyle)),
          if (chip != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _peach,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                chip!,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _brown,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

BoxDecoration _card({double radius = 24}) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _peach, width: 1.5),
  boxShadow: [
    BoxShadow(
      color: _brown.withValues(alpha: 0.08),
      blurRadius: 16,
      offset: const Offset(0, 8),
    ),
  ],
);

// ---------------------------------------------------------
// Departure board
// ---------------------------------------------------------

/// The trip announced like a bus departure board: destination, split-flap
/// tiles for date / time / duration, and a little bus driving along the road.
class _DepartureBoard extends StatelessWidget {
  const _DepartureBoard({required this.request});

  final SchoolTripRequestEntity request;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final d = request.preferredDate;
    final status = _statusColor(request.status);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _card(radius: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Ember header strip, like the lit top row of a departures screen.
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: _ember,
              ),
            ),
            child: Row(
              children: [
                const Text('🚏', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'trip_schedule'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: status,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _statusLabel(request.status),
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: status,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'school_name'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  request.schoolName.isEmpty ? '—' : request.schoolName,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _FlapTile(
                        emoji: '📅',
                        label: 'date'.tr(),
                        value: '${d.day}',
                        unit: '${DateFormat('MMMM', lang).format(d)} ${d.year}',
                      ),
                    ),
                    if (request.preferredTime != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FlapTile(
                          emoji: '⏰',
                          label: 'time'.tr(),
                          value:
                              formatTripTime(request.preferredTime) ??
                              request.preferredTime!,
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: _FlapTile(
                        emoji: '⏳',
                        label: 'duration'.tr(),
                        value: '${request.durationHours}',
                        unit: 'hours'.tr(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const _BusRoad(),
        ],
      ),
    );
  }
}

/// A split-flap style tile: peach face cut by a thin hinge line.
class _FlapTile extends StatelessWidget {
  const _FlapTile({
    required this.emoji,
    required this.label,
    required this.value,
    this.unit,
  });

  final String emoji;
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$emoji  $label',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: _brown,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 64,
          decoration: BoxDecoration(
            color: _cream,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Stack(
            children: [
              // Hinge line across the middle of the flap.
              Center(
                child: Container(
                  height: 1.5,
                  color: _peach.withValues(alpha: 0.9),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          // Day numbers, hours and "14:30" all read LTR.
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            height: 1.1,
                          ),
                        ),
                      ),
                      if (unit != null)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            unit!,
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: _ember.last,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dashed road with a bus looping from start to end.
class _BusRoad extends StatefulWidget {
  const _BusRoad();

  @override
  State<_BusRoad> createState() => _BusRoadState();
}

class _BusRoadState extends State<_BusRoad>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 18,
            end: 18,
            bottom: 12,
            child: const _DashedLine(color: _peach, dash: 10, gap: 7),
          ),
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) => Align(
              alignment: AlignmentDirectional(-1 + 2 * _c.value, 0.2),
              child: child,
            ),
            // The bus emoji faces left; it drives toward the reading end.
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Transform.flip(
                flipX: !rtl,
                child: const Text('🚌', style: TextStyle(fontSize: 22)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine({required this.color, this.dash = 6, this.gap = 5});

  final Color color;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final n = (c.maxWidth / (dash + gap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            n,
            (_) => Container(
              width: dash,
              height: 3,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------
// Route stops (status progress)
// ---------------------------------------------------------

class _Stop {
  const _Stop(this.emoji, this.label, {this.halt = false, this.note});

  final String emoji;
  final String label;
  final bool halt;
  final String? note;
}

/// The request status drawn as a bus route: every stage is a stop, the bus
/// waits at the current one, and a red terminal stop ends the route when the
/// request was rejected or cancelled.
class _RouteStops extends StatelessWidget {
  const _RouteStops({required this.request});

  final SchoolTripRequestEntity request;

  @override
  Widget build(BuildContext context) {
    final s = request.status;
    final deposit =
        request.paymentOption == 'deposit' ||
        request.depositAmount != null ||
        s == TripRequestStatus.depositPaid;

    final route = <_Stop>[
      _Stop('📝', tr('status_pending')),
      _Stop('🔍', tr('status_under_review')),
      _Stop(
        '💳',
        s == TripRequestStatus.invoiced
            ? tr('status_invoiced')
            : tr('trip_status_ready_for_payment'),
      ),
      if (deposit) _Stop('🪙', tr('status_deposit_paid')),
      _Stop('✅', tr('status_paid')),
      _Stop('🎉', tr('status_completed')),
    ];

    late final int current;
    List<_Stop> stops = route;
    switch (s) {
      case TripRequestStatus.pending:
      case TripRequestStatus.unknown:
        current = 0;
      case TripRequestStatus.underReview:
        current = 1;
      case TripRequestStatus.approved:
      case TripRequestStatus.invoiced:
        current = 2;
      case TripRequestStatus.depositPaid:
        current = 3;
      case TripRequestStatus.paid:
        current = route.length - 2;
      case TripRequestStatus.completed:
        current = route.length - 1;
      case TripRequestStatus.rejected:
      case TripRequestStatus.cancelled:
        final reached = s == TripRequestStatus.rejected ? 2 : 1;
        final reason = request.rejectionReason?.trim();
        stops = [
          ...route.take(reached),
          _Stop(
            s == TripRequestStatus.rejected ? '⛔' : '🛑',
            _statusLabel(s),
            halt: true,
            note:
                s == TripRequestStatus.rejected &&
                    reason != null &&
                    reason.isNotEmpty
                ? reason
                : null,
          ),
        ];
        current = stops.length - 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(emoji: '🗺️', title: 'trip_status_progress'.tr()),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: _card(),
          child: Column(
            children: [
              for (var i = 0; i < stops.length; i++)
                _StopRow(
                  stop: stops[i],
                  first: i == 0,
                  last: i == stops.length - 1,
                  passed: i < current,
                  current: i == current,
                  // The final stop is "reached" rather than "waiting".
                  done: i == current && i == stops.length - 1 && !stops[i].halt,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.first,
    required this.last,
    required this.passed,
    required this.current,
    required this.done,
  });

  final _Stop stop;
  final bool first;
  final bool last;
  final bool passed;
  final bool current;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final accent = stop.halt ? _red : _ember.last;
    final upcoming = !passed && !current;

    Widget marker;
    if (passed || done) {
      marker = Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: _ember),
        ),
        child: const Icon(Icons.check_rounded, color: Colors.white, size: 20),
      );
    } else if (current) {
      marker =
          Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Text(stop.emoji, style: const TextStyle(fontSize: 16)),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(1, 1),
                end: const Offset(1.08, 1.08),
                duration: 900.ms,
              );
    } else {
      marker = Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: _cream, shape: BoxShape.circle),
        child: Opacity(
          opacity: 0.45,
          child: Text(stop.emoji, style: const TextStyle(fontSize: 15)),
        ),
      );
    }

    Widget pole(bool on, bool visible) => Container(
      width: 4,
      decoration: BoxDecoration(
        color: !visible ? Colors.transparent : (on ? null : _peach),
        gradient: visible && on
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _ember,
              )
            : null,
        borderRadius: BorderRadius.circular(2),
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                SizedBox(height: 6, child: pole(passed || current, !first)),
                marker,
                Expanded(child: pole(passed, !last)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 12, bottom: last ? 4 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          stop.label,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: current ? 15 : 13.5,
                            fontWeight: current
                                ? FontWeight.w900
                                : FontWeight.w800,
                            color: current
                                ? accent
                                : (upcoming
                                      ? _brown.withValues(alpha: 0.6)
                                      : _ink),
                          ),
                        ),
                      ),
                      if (current && !stop.halt && !done) ...[
                        const SizedBox(width: 8),
                        Transform.flip(
                              flipX:
                                  Directionality.of(context) ==
                                  TextDirection.ltr,
                              child: const Text(
                                '🚌',
                                style: TextStyle(fontSize: 18),
                              ),
                            )
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .moveY(begin: -2, end: 2, duration: 600.ms),
                      ],
                    ],
                  ),
                  if (stop.note != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      stop.note!,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// Boarding info + fare
// ---------------------------------------------------------

class _BoardingInfo extends StatelessWidget {
  const _BoardingInfo({required this.request});

  final SchoolTripRequestEntity request;

  double get _computedAddOnsTotal => request.addOns.fold<double>(
    0,
    (sum, item) => sum + (item.price * item.quantity),
  );

  double get _computedTicketsTotal {
    final perStudent =
        request.pricePerStudent ??
        ((request.quotedPrice ?? 0) /
            (request.studentsCount == 0 ? 1 : request.studentsCount));
    return perStudent * request.studentsCount;
  }

  String get _paymentOptionLabel {
    if (request.paymentOption == 'deposit') {
      return tr('trip_pay_deposit');
    }
    return tr('trip_pay_full');
  }

  @override
  Widget build(BuildContext context) {
    final currency = 'currency'.tr();
    final remainingBalance = tripRemainingBalanceSar(request);
    final grand =
        request.totalPrice ??
        request.quotedPrice ??
        (_computedTicketsTotal + _computedAddOnsTotal);
    final hasDeposit =
        request.paymentOption == 'deposit' || request.depositAmount != null;
    final notes = request.specialRequirements;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(emoji: '🎒', title: 'trip_basic_info'.tr()),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Boarding cells.
              Row(
                children: [
                  Expanded(
                    child: _BoardingCell(
                      emoji: '🧒',
                      label: 'students_count'.tr(),
                      value: request.studentsCount.toString(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BoardingCell(
                      emoji: '💳',
                      label: 'trip_payment_option'.tr(),
                      value: _paymentOptionLabel,
                    ),
                  ),
                ],
              ),
              if (request.pricePerStudent != null) ...[
                const SizedBox(height: 10),
                _BoardingCell(
                  emoji: '🏷️',
                  label: 'trip_price_per_student'.tr(),
                  value:
                      '${_formatCurrency(request.pricePerStudent!)} $currency',
                ),
              ],
              if (notes != null && notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                _BoardingCell(
                  emoji: '📝',
                  label: 'special_requirements'.tr(),
                  value: notes,
                ),
              ],
              const SizedBox(height: 16),
              const _DashedLine(color: _peach),
              const SizedBox(height: 12),
              // Fare lines.
              _FareLine(
                label: 'trip_tickets_total'.tr(),
                value:
                    '${_formatCurrency(request.ticketsTotal ?? _computedTicketsTotal)} $currency',
              ),
              _FareLine(
                label: 'trip_addons_total'.tr(),
                value:
                    '${_formatCurrency(request.addOnsTotal ?? _computedAddOnsTotal)} $currency',
              ),
              if (hasDeposit) ...[
                _FareLine(
                  label: 'trip_deposit'.tr(),
                  value:
                      '${_formatCurrency(request.depositAmount ?? (grand * 0.2))} $currency',
                ),
                if (remainingBalance > 0)
                  _FareLine(
                    label: 'trip_remaining_balance'.tr(),
                    value: '${_formatCurrency(remainingBalance)} $currency',
                    accent: _amber,
                  ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _cream,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _peach, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Text('💰', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'trip_grand_total'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                        ),
                      ),
                    ),
                    Text(
                      _formatCurrency(grand),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: _ember.last,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      currency,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _brown,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BoardingCell extends StatelessWidget {
  const _BoardingCell({
    required this.emoji,
    required this.label,
    required this.value,
  });

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FareLine extends StatelessWidget {
  const _FareLine({required this.label, required this.value, this.accent});

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: accent ?? _sun,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _brown,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: accent ?? _ink,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// Add-ons ("on board")
// ---------------------------------------------------------

class _CargoSection extends StatefulWidget {
  const _CargoSection({required this.request});

  final SchoolTripRequestEntity request;

  @override
  State<_CargoSection> createState() => _CargoSectionState();
}

class _CargoSectionState extends State<_CargoSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final addOns = widget.request.addOns;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _peach,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text('🧺', style: TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('trip_addons'.tr(), style: _titleStyle),
                        Text(
                          tr('addons_count', args: [addOns.length.toString()]),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _brown,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _open ? _ember.last : _brown,
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Column(
                      children: [
                        const _DashedLine(color: _peach),
                        const SizedBox(height: 6),
                        for (final addon in addOns)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _cream,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    '⭐',
                                    style: TextStyle(fontSize: 16),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        addon.name,
                                        style: const TextStyle(
                                          fontFamily: 'MontserratArabic',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: _ink,
                                        ),
                                      ),
                                      Text(
                                        tr(
                                          'addon_details',
                                          args: [
                                            addon.quantity.toString(),
                                            addon.price.toString(),
                                          ],
                                        ),
                                        style: const TextStyle(
                                          fontFamily: 'MontserratArabic',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _brown,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// Actions (payment / cancel)
// ---------------------------------------------------------

class _ActionsSection extends StatelessWidget {
  const _ActionsSection({
    required this.request,
    required this.isSubmitting,
    required this.supportsSamsungPay,
    required this.onCancel,
    this.onAfterSuccessfulPayment,
  });

  final SchoolTripRequestEntity request;
  final bool isSubmitting;
  final bool supportsSamsungPay;
  final VoidCallback onCancel;
  final Future<void> Function()? onAfterSuccessfulPayment;

  double? get payableAmount {
    final v = tripPayableAmountSar(request);
    if (v <= 0) return null;
    return v;
  }

  String get payableAmountLabel => tripPayableAmountLabel(request);

  bool get canCancel =>
      request.status == TripRequestStatus.pending ||
      request.status == TripRequestStatus.underReview ||
      request.status == TripRequestStatus.approved;

  @override
  Widget build(BuildContext context) {
    if (request.status == TripRequestStatus.rejected ||
        request.status == TripRequestStatus.paid ||
        request.status == TripRequestStatus.completed ||
        request.status == TripRequestStatus.cancelled) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (request.status == TripRequestStatus.depositPaid)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _sun.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _sun.withValues(alpha: 0.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🏢', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'trip_remaining_pay_at_branch'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.6,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if ((request.status == TripRequestStatus.approved ||
                request.status == TripRequestStatus.invoiced) &&
            payableAmount != null)
          Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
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
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('🎫', style: TextStyle(fontSize: 18)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'trip_payment_section_title'.tr(),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 14,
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
                            payableAmountLabel,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatCurrency(payableAmount!),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'currency'.tr(),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _sun,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        _showPaymentMethodDialog(
                          context,
                          request,
                          supportsSamsungPay,
                          onAfterSuccessfulPayment,
                        );
                      },
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Iconsax.card, color: _ember.last, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'pay_now'.tr(),
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _ember.last,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
              .animate()
              .fadeIn(duration: 320.ms)
              .scale(begin: const Offset(0.97, 0.97), end: const Offset(1, 1)),
        if (canCancel) ...[
          const SizedBox(height: 14),
          GestureDetector(
            onTap: isSubmitting ? () {} : onCancel,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _red.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSubmitting)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _red,
                      ),
                    )
                  else
                    const Icon(Iconsax.close_circle, color: _red, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'cancel_trip_request'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _red,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showPaymentMethodDialog(
    BuildContext context,
    SchoolTripRequestEntity request,
    bool supportsSamsungPay,
    Future<void> Function()? onAfterSuccessfulPayment,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => _PlayfulDialog(
        emoji: '💸',
        title: 'select_payment_method'.tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MethodTile(
              emoji: '💳',
              label: 'credit_card'.tr(),
              onTap: () {
                Navigator.pop(dialogContext);
                _processPayment(
                  context,
                  request,
                  'credit_card',
                  onAfterSuccessfulPayment,
                );
              },
            ),
            const SizedBox(height: 10),
            _MethodTile(
              emoji: '👛',
              label: 'wallet'.tr(),
              onTap: () {
                Navigator.pop(dialogContext);
                _processPayment(
                  context,
                  request,
                  'wallet',
                  onAfterSuccessfulPayment,
                );
              },
            ),
          ],
        ),
        actions: [
          Expanded(
            child: _PillButton(
              label: 'cancel'.tr(),
              onTap: () => Navigator.pop(dialogContext),
            ),
          ),
        ],
      ),
    );
  }

  void _processPayment(
    BuildContext context,
    SchoolTripRequestEntity request,
    String method,
    Future<void> Function()? onAfterSuccessfulPayment,
  ) {
    try {
      payments_di.initPayments();
    } catch (_) {}

    final paymentCubit = payments_di.sl<PaymentCubit>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => BlocProvider.value(
        value: paymentCubit,
        child: BlocConsumer<PaymentCubit, PaymentState>(
          listener: (ctx, state) async {
            if (state is PaymentIntentCreated) {
              final redirect = state.intent.redirectUrl;
              if (redirect != null && redirect.isNotEmpty) {
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('complete_payment_open_page'.tr()),
                    backgroundColor: _ember.last,
                  ),
                );
              } else if (method == 'samsung_pay' ||
                  state.intent.isEmbeddedWalletFlow) {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!context.mounted) return;
                  final payable =
                      state.intent.amount ?? tripPayableAmountSar(request);
                  final paid = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => SamsungPayPaymentPage(
                        tripRequestId: request.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                        walletSessionData: state.intent.walletSessionData,
                      ),
                    ),
                  );
                  if (paid == true) {
                    await onAfterSuccessfulPayment?.call();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('payment_success'.tr()),
                        backgroundColor: _green,
                      ),
                    );
                  }
                });
              } else if (method == 'credit_card') {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!context.mounted) return;
                  final payable =
                      state.intent.amount ?? tripPayableAmountSar(request);
                  final paid = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => TripRequestMoyasarPaymentPage(
                        tripRequestId: request.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                      ),
                    ),
                  );
                  if (!context.mounted) return;
                  if (paid == true) {
                    await onAfterSuccessfulPayment?.call();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('payment_success'.tr()),
                        backgroundColor: _green,
                      ),
                    );
                  }
                });
              }
            } else if (state is PaymentSuccess) {
              Navigator.pop(dialogContext);
              await onAfterSuccessfulPayment?.call();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('payment_success'.tr()),
                  backgroundColor: _green,
                ),
              );
            } else if (state is PaymentFailure) {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.message), backgroundColor: _red),
              );
            }
          },
          builder: (ctx, state) {
            return Dialog(
              backgroundColor: _cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🚌', style: TextStyle(fontSize: 40))
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveX(begin: -8, end: 8, duration: 700.ms),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: 140,
                      child: LinearProgressIndicator(
                        color: _ember.last,
                        backgroundColor: _peach,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state is PaymentLoading
                          ? 'processing_payment'.tr()
                          : state is PaymentIntentCreated
                          ? 'waiting_for_payment'.tr()
                          : 'please_wait'.tr(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    paymentCubit.payForTripRequest(
      tripRequestId: request.id,
      amount: tripPayableAmountSar(request),
      method: method,
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.emoji,
    required this.label,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _peach, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _cream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
            ),
            Icon(
              Iconsax.arrow_left_2,
              size: 16,
              color: _ember.last,
              textDirection: Directionality.of(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cream rounded dialog with a big emoji, a title, a body and a button row.
class _PlayfulDialog extends StatelessWidget {
  const _PlayfulDialog({
    required this.emoji,
    required this.title,
    required this.body,
    required this.actions,
  });

  final String emoji;
  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: _cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Text(
                emoji,
                style: const TextStyle(fontSize: 42),
              ).animate().scale(duration: 360.ms, curve: Curves.easeOutBack),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 14),
            body,
            const SizedBox(height: 18),
            Row(children: actions),
          ],
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback onTap;

  /// Filled colour; null draws a white outlined button.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final filled = color != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? color : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: filled ? null : Border.all(color: _peach, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: filled ? Colors.white : _brown,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// Tickets
// ---------------------------------------------------------

class _TicketsSection extends StatelessWidget {
  const _TicketsSection({
    required this.request,
    required this.tickets,
    required this.loadingTickets,
  });

  final SchoolTripRequestEntity request;
  final List<Map<String, dynamic>> tickets;
  final bool loadingTickets;

  @override
  Widget build(BuildContext context) {
    final ticketsDataSource = TicketsRemoteDataSourceImpl(
      dio: DioClient.instance,
    );

    if (!_hasTickets(request.status)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          emoji: '🎟️',
          title: 'tickets'.tr(),
          chip: tickets.isEmpty ? null : '${tickets.length}',
        ),
        if (loadingTickets)
          Container(
            height: 120,
            alignment: Alignment.center,
            decoration: _card(),
            child: CircularProgressIndicator(color: _ember.last),
          )
        else if (tickets.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: _card(),
            child: Column(
              children: [
                const Text('🎫', style: TextStyle(fontSize: 38))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .rotate(begin: -0.04, end: 0.04, duration: 1200.ms),
                const SizedBox(height: 10),
                Text(
                  'no_tickets'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tickets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              final ticketId = ticket['id']?.toString() ?? '';
              final status =
                  ticket['status']?.toString().toLowerCase() ?? 'valid';
              final validFrom = ticket['validFrom'] != null
                  ? DateTime.tryParse(ticket['validFrom'].toString())
                  : null;
              final validUntil = ticket['validUntil'] != null
                  ? DateTime.tryParse(ticket['validUntil'].toString())
                  : null;
              final createdAt = ticket['createdAt'] != null
                  ? DateTime.tryParse(ticket['createdAt'].toString())
                  : null;
              final holderName = ticket['holderName']?.toString();

              return ModernTicketWidget(
                ticketId: ticketId,
                status: status,
                personNumber: index + 1,
                totalPersons: tickets.length,
                holderName: holderName,
                validFrom: validFrom,
                validUntil: validUntil,
                createdAt: createdAt,
                onViewQr: () async {
                  try {
                    final qr = await ticketsDataSource.getTicketQr(ticketId);
                    if (!context.mounted) return;

                    showDialog(
                      context: context,
                      builder: (dialogContext) => Dialog(
                        backgroundColor: _cream,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🎟️', style: TextStyle(fontSize: 34)),
                              const SizedBox(height: 6),
                              Text(
                                'qr_code'.tr(),
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: _peach, width: 1.5),
                                ),
                                child: qr.startsWith('data:image')
                                    ? Image.memory(
                                        base64Decode(qr.split(',').last),
                                      )
                                    : SelectableText(qr),
                              ),
                              const SizedBox(height: 18),
                              GestureDetector(
                                onTap: () async {
                                  try {
                                    HapticFeedback.selectionClick();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('share'.tr())),
                                    );
                                    await shareTicketQrPreferWhatsApp(
                                      context: context,
                                      ticketId: ticketId,
                                      qrData: qr,
                                    );
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('unknown_error'.tr()),
                                      ),
                                    );
                                  }
                                },
                                child: Container(
                                  height: 52,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: _ember,
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Iconsax.share,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'share'.tr(),
                                        style: const TextStyle(
                                          fontFamily: 'MontserratArabic',
                                          fontSize: 15,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('unknown_error'.tr())),
                    );
                  }
                },
              );
            },
          ),
      ],
    );
  }
}

// ---------------------------------------------------------
// Loading / not found
// ---------------------------------------------------------

class _BusLoader extends StatelessWidget {
  const _BusLoader();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🚌', style: TextStyle(fontSize: 46))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 500.ms),
          const SizedBox(height: 14),
          SizedBox(
            width: 120,
            child: LinearProgressIndicator(
              color: _ember.last,
              backgroundColor: _peach,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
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
                child: const Text('🚏', style: TextStyle(fontSize: 52)),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1300.ms),
          const SizedBox(height: 20),
          Text(
            'trip_request_not_found'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _brown,
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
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
    );
  }
}
