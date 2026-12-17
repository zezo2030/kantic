import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:iconsax/iconsax.dart';
import '../widgets/subscription_ticket_widget.dart';
import '../../../auth/di/auth_injection.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../domain/usecases/get_subscription_details_usecase.dart';
import '../../data/models/subscription_purchase_model.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import 'subscription_moyasar_payment_page.dart';
import 'subscription_usage_logs_page.dart';
import '../../../booking/data/datasources/einvoice_api.dart';
import '../../../booking/presentation/widgets/einvoice_card.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);
const _red = Color(0xFFD7263D);
const _amber = Color(0xFFE09A00);

/// Hours shown without a trailing ".0".
String _hrs(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

/// Midnight UTC of the local calendar day, so day maths ignores DST.
DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

String _date(DateTime d, String lang) =>
    '${d.day} ${DateFormat('MMMM', lang).format(d)} ${d.year}';

/// Stands in for the validity calendar until a scheduled subscription starts.
class _ScheduledNote extends StatelessWidget {
  const _ScheduledNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Row(
        children: [
          const Text('⏳', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'subscriptions_scheduled'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'subscription_scheduled_note'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12.5,
                    height: 1.5,
                    color: _ink,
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

class SubscriptionDetailsPage extends StatefulWidget {
  final String purchaseId;

  const SubscriptionDetailsPage({super.key, required this.purchaseId});

  @override
  State<SubscriptionDetailsPage> createState() =>
      _SubscriptionDetailsPageState();
}

class _SubscriptionDetailsPageState extends State<SubscriptionDetailsPage> {
  SubscriptionPurchaseModel? _purchase;
  bool _loading = true;
  String? _error;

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
      final p = await sl<GetSubscriptionDetailsUseCase>()(widget.purchaseId);
      setState(() {
        _purchase = p;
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
                if (!context.mounted || _purchase == null) return;
                final paid = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => SubscriptionMoyasarPaymentPage(
                      subscriptionPurchaseId: widget.purchaseId,
                      paymentId: state.intent.paymentId,
                      amount:
                          state.intent.amount ??
                          _payAmountFromSnapshot(_purchase!),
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
                        ? const _CalendarLoader()
                        : _error != null
                        ? _buildError()
                        : _purchase == null
                        ? const SizedBox.shrink()
                        : _buildContent(),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: _purchase != null ? _buildBottomBar() : null,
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
                  width: 100,
                  height: 100,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  child: const Text('🗓️', style: TextStyle(fontSize: 46)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.03, end: 0.03, duration: 1300.ms),
            const SizedBox(height: 18),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                color: _brown,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 22),
            _EmberButton(
              icon: Iconsax.refresh,
              label: 'retry'.tr(),
              onTap: _load,
              compact: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final p = _purchase!;

    Widget enter(Widget child, int i) => child
        .animate(delay: (90 * i).ms)
        .fadeIn(duration: 320.ms)
        .slideY(begin: 0.08, end: 0);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SubscriptionTicketWidget(
            purchase: p,
            onViewQr: () {
              if (p.qrData != null && p.qrData!.isNotEmpty) {
                _showQrDialog(context, p.qrData!);
              } else {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('no_qr_available'.tr())));
              }
            },
            onCopyId: () {
              Clipboard.setData(ClipboardData(text: p.id));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('id_copied'.tr())));
            },
          ),
          const SizedBox(height: 20),
          enter(
            p.isScheduled
                ? const _ScheduledNote()
                : _ValidityCalendar(purchase: p),
            0,
          ),
          const SizedBox(height: 18),
          if (p.remainingHours != null || p.totalHours != null) ...[
            enter(_UsageMeter(purchase: p), 1),
            const SizedBox(height: 18),
          ],
          enter(_PaymentStrip(purchase: p), 2),
          const SizedBox(height: 18),
          EInvoiceCard(recordId: p.id, source: EInvoiceSource.subscription),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _showQrDialog(BuildContext context, String qrData) {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '📲',
                style: TextStyle(fontSize: 38),
              ).animate().scale(duration: 360.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 8),
              Text(
                'my_qr_code'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'use_at_counter'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _brown,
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
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 200,
                ),
              ),
              const SizedBox(height: 18),
              _EmberButton(
                icon: Icons.check_rounded,
                label: 'close'.tr(),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _purchaseNeedsPayment(SubscriptionPurchaseModel p) {
    final st = p.status.toLowerCase();
    if (st.contains('cancel') || st.contains('refund')) return false;
    final ps = p.paymentStatus.toLowerCase().trim();
    const paidStates = {
      'paid',
      'completed',
      'success',
      'succeeded',
      'complete',
    };
    return !paidStates.contains(ps);
  }

  double _payAmountFromSnapshot(SubscriptionPurchaseModel p) {
    final snap = p.planSnapshot;
    const keys = ['totalPrice', 'amount', 'total', 'grandTotal', 'price'];
    for (final k in keys) {
      final raw = snap[k];
      if (raw is num) return raw.toDouble();
      final parsed = double.tryParse(raw?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  Widget _buildBottomBar() {
    final p = _purchase!;
    final needsPayment = _purchaseNeedsPayment(p);
    final bottomPad = MediaQuery.of(context).padding.bottom + 14;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: needsPayment
          ? BlocBuilder<PaymentCubit, PaymentState>(
              builder: (context, payState) {
                final busy = payState is PaymentLoading;
                return _EmberButton(
                  icon: Iconsax.card_send,
                  label: 'pay_now'.tr(),
                  busy: busy,
                  onTap: busy
                      ? null
                      : () {
                          payments_di.initPayments();
                          context
                              .read<PaymentCubit>()
                              .payForSubscriptionPurchase(
                                subscriptionPurchaseId: widget.purchaseId,
                                amount: _payAmountFromSnapshot(p),
                              );
                        },
                );
              },
            )
          : _EmberButton(
              icon: Iconsax.document_text,
              label: 'subscription_usage_logs'.tr(),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SubscriptionUsageLogsPage(
                      purchaseId: widget.purchaseId,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------
// Chrome
// ---------------------------------------------------------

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
              'subscription_details'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('🗓️', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 1200.ms),
        ],
      ),
    );
  }
}

class _EmberButton extends StatelessWidget {
  const _EmberButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: disabled && !busy ? 0.5 : 1,
        child: Container(
          height: compact ? 46 : 54,
          padding: EdgeInsets.symmetric(horizontal: compact ? 26 : 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: _ember,
            ),
            borderRadius: BorderRadius.circular(compact ? 30 : 18),
            boxShadow: compact
                ? null
                : [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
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
                Icon(icon, size: 20, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarLoader extends StatelessWidget {
  const _CalendarLoader();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🗓️', style: TextStyle(fontSize: 46))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 550.ms),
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

// ---------------------------------------------------------
// Validity calendar
// ---------------------------------------------------------

/// A month grid where every day the subscription is valid gets a dot: spent
/// days are peach, today glows ember and the days still ahead are green.
/// The user can page between the months the subscription covers.
class _ValidityCalendar extends StatefulWidget {
  const _ValidityCalendar({required this.purchase});

  final SubscriptionPurchaseModel purchase;

  @override
  State<_ValidityCalendar> createState() => _ValidityCalendarState();
}

class _ValidityCalendarState extends State<_ValidityCalendar> {
  late DateTime _month;

  DateTime get _start => _day(widget.purchase.startedAt);
  DateTime? get _end =>
      widget.purchase.endsAt == null ? null : _day(widget.purchase.endsAt!);
  DateTime get _today => _day(DateTime.now());

  DateTime get _firstMonth => DateTime.utc(_start.year, _start.month);
  DateTime get _lastMonth {
    final end = _end;
    if (end != null) return DateTime.utc(end.year, end.month);
    final t = _today.isAfter(_start) ? _today : _start;
    return DateTime.utc(t.year, t.month);
  }

  @override
  void initState() {
    super.initState();
    // Open on the month that matters now: today if inside the range,
    // otherwise the nearest edge of the validity.
    final t = DateTime.utc(_today.year, _today.month);
    if (t.isBefore(_firstMonth)) {
      _month = _firstMonth;
    } else if (t.isAfter(_lastMonth)) {
      _month = _lastMonth;
    } else {
      _month = t;
    }
  }

  void _shift(int delta) {
    final next = DateTime.utc(_month.year, _month.month + delta);
    if (next.isBefore(_firstMonth) || next.isAfter(_lastMonth)) return;
    HapticFeedback.selectionClick();
    setState(() => _month = next);
  }

  bool _valid(DateTime d) {
    final end = _end;
    return !d.isBefore(_start) && (end == null || !d.isAfter(end));
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final loc = MaterialLocalizations.of(context);
    final p = widget.purchase;
    final end = _end;
    final today = _today;
    final expired = p.isExpired;

    // Progress through the validity window.
    final totalDays = end == null ? null : end.difference(_start).inDays + 1;
    final passedDays = today.isBefore(_start)
        ? 0
        : (end != null && today.isAfter(end)
              ? totalDays!
              : today.difference(_start).inDays + 1);
    final left = end == null
        ? null
        : (end.difference(today).inDays).clamp(0, 1 << 30);

    String chip;
    Color chipColor;
    if (expired) {
      chip = 'expired'.tr();
      chipColor = _red;
    } else if (left == null) {
      chip = 'subscription_unlimited'.tr();
      chipColor = _green;
    } else {
      chip = '$left ${'days_left'.tr()}';
      chipColor = left <= 3 ? _amber : _green;
    }

    // Grid geometry.
    final firstDow = loc.firstDayOfWeekIndex; // 0 = Sunday
    final lead = (_month.weekday % 7 - firstDow + 7) % 7;
    final daysInMonth = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final cells = lead + daysInMonth;
    final rows = (cells / 7).ceil();

    final canBack = _month.isAfter(_firstMonth);
    final canNext = _month.isBefore(_lastMonth);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('📆', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'subscription_validity'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: chipColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  chip,
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: chipColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // From → to.
          Row(
            children: [
              Expanded(
                child: _EdgeDate(
                  emoji: '🚀',
                  label: 'start_date'.tr(),
                  value: _date(p.startedAt, lang),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                // Material arrows mirror themselves in RTL.
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: _ember.first,
                ),
              ),
              Expanded(
                child: _EdgeDate(
                  emoji: '🏁',
                  label: 'end_date'.tr(),
                  value: p.endsAt == null
                      ? 'subscription_unlimited'.tr()
                      : _date(p.endsAt!, lang),
                ),
              ),
            ],
          ),
          if (totalDays != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Stack(
                  children: [
                    Container(color: _green.withValues(alpha: 0.16)),
                    FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: totalDays == 0
                          ? 1
                          : (passedDays / totalDays).clamp(0.0, 1.0),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: _ember),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$passedDays / $totalDays ${'days'.tr()}',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: _brown,
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Month switcher.
          Row(
            children: [
              _NavButton(
                icon: Icons.chevron_left_rounded,
                enabled: canBack,
                onTap: () => _shift(-1),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    '${DateFormat('MMMM', lang).format(_month)} ${_month.year}',
                    key: ValueKey(_month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ),
              ),
              _NavButton(
                icon: Icons.chevron_right_rounded,
                enabled: canNext,
                onTap: () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    loc.narrowWeekdays[(firstDow + i) % 7],
                    textAlign: TextAlign.center,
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
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Column(
              key: ValueKey(_month),
              children: [
                for (var r = 0; r < rows; r++)
                  Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final n = r * 7 + c - lead + 1;
                              if (n < 1 || n > daysInMonth) {
                                return const SizedBox(height: 40);
                              }
                              final d = DateTime.utc(
                                _month.year,
                                _month.month,
                                n,
                              );
                              return _DayDot(
                                day: n,
                                valid: _valid(d),
                                isToday: d == today,
                                past: d.isBefore(today),
                                edge: d == _start || d == end,
                              );
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              _Legend(color: _peach, label: 'subscription_days_passed'.tr()),
              _Legend(color: _ember.last, label: 'today'.tr()),
              _Legend(
                color: _green.withValues(alpha: 0.35),
                label: 'subscription_days_ahead'.tr(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EdgeDate extends StatelessWidget {
  const _EdgeDate({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$emoji $label',
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: _brown,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled ? 1 : 0.3,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _cream,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Icon(icon, size: 22, color: _ink),
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.day,
    required this.valid,
    required this.isToday,
    required this.past,
    required this.edge,
  });

  final int day;
  final bool valid;
  final bool isToday;
  final bool past;

  /// First or last day of the subscription.
  final bool edge;

  @override
  Widget build(BuildContext context) {
    Color? fill;
    Gradient? gradient;
    Color text;
    FontWeight weight = FontWeight.w800;

    if (valid && isToday) {
      gradient = const LinearGradient(colors: _ember);
      text = Colors.white;
      weight = FontWeight.w900;
    } else if (valid && past) {
      fill = _peach;
      text = _brown;
    } else if (valid) {
      fill = _green.withValues(alpha: 0.16);
      text = _green;
      weight = FontWeight.w900;
    } else {
      text = isToday ? _ink : _brown.withValues(alpha: 0.35);
    }

    Widget dot = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        gradient: gradient,
        shape: BoxShape.circle,
        border: edge && valid
            ? Border.all(color: _ember.first, width: 2)
            : (isToday && !valid
                  ? Border.all(color: _peach, width: 1.5)
                  : null),
      ),
      child: Text(
        '$day',
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 12.5,
          fontWeight: weight,
          color: text,
        ),
      ),
    );

    if (valid && isToday) {
      dot = dot
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scale(
            begin: const Offset(1, 1),
            end: const Offset(1.1, 1.1),
            duration: 800.ms,
          );
    }

    return SizedBox(height: 40, child: Center(child: dot));
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _brown,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------
// Usage meter
// ---------------------------------------------------------

/// Remaining hours as a segmented battery-style meter that fills on open.
class _UsageMeter extends StatelessWidget {
  const _UsageMeter({required this.purchase});

  final SubscriptionPurchaseModel purchase;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    final double progress = (p.totalHours == null || p.totalHours == 0)
        ? 1.0
        : (p.remainingHours ?? p.totalHours!) / p.totalHours!;
    final level = progress.clamp(0.0, 1.0);
    final tone = level > 0.3 ? _ember.last : (level > 0 ? _amber : _red);

    const segments = 12;
    final lit = (level * segments).ceil();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('⏱️', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'subscriptions_remaining_hours'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: p.remainingHours ?? 0),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Text(
                  p.remainingHours == null
                      ? '—'
                      : _hrs(v == p.remainingHours ? v : v.roundToDouble()),
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: tone,
                    height: 1.05,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  p.totalHours == null
                      ? 'hours'.tr()
                      : '/ ${_hrs(p.totalHours!)} ${'hours'.tr()}',
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Battery body + cap.
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _peach, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < segments; i++)
                        Expanded(
                          child:
                              Container(
                                    height: 22,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i < lit
                                          ? tone
                                          : _peach.withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  )
                                  .animate(delay: (45 * i).ms)
                                  .fadeIn(duration: 200.ms)
                                  .scaleY(begin: 0.4, end: 1),
                        ),
                    ],
                  ),
                ),
              ),
              Container(
                width: 6,
                height: 14,
                margin: const EdgeInsetsDirectional.only(start: 2),
                decoration: const BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadiusDirectional.horizontal(
                    end: Radius.circular(3),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatChip(
                  emoji: '🔋',
                  label: 'subscriptions_total_hours'.tr(),
                  value: p.totalHours != null
                      ? '${_hrs(p.totalHours!)} ${'hours'.tr()}'
                      : '—',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  emoji: '☀️',
                  label: 'subscriptions_daily_limit'.tr(),
                  value: p.dailyHoursLimit != null
                      ? '${_hrs(p.dailyHoursLimit!)} ${'hours'.tr()}'
                      : 'subscription_unlimited'.tr(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _sun.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: _ink,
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

// ---------------------------------------------------------
// Payment status
// ---------------------------------------------------------

class _PaymentStrip extends StatelessWidget {
  const _PaymentStrip({required this.purchase});

  final SubscriptionPurchaseModel purchase;

  @override
  Widget build(BuildContext context) {
    final ps = purchase.paymentStatus.toLowerCase();
    final paid = ps == 'paid' || ps == 'completed';
    final color = paid ? _green : _amber;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: _card(radius: 20),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(paid ? '✅' : '⏳', style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'payment_status'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              purchase.paymentStatus.tr(),
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
