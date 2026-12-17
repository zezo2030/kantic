import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../auth/di/auth_injection.dart';
import '../../domain/usecases/get_subscription_usage_logs_usecase.dart';
import '../../data/models/subscription_usage_log_model.dart';
import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Days drawn in the activity strip.
const _stripDays = 14;

String _hrs(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

BoxDecoration _card({double radius = 22}) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _peach, width: 1.5),
  boxShadow: [
    BoxShadow(
      color: _brown.withValues(alpha: 0.08),
      blurRadius: 14,
      offset: const Offset(0, 6),
    ),
  ],
);

class SubscriptionUsageLogsPage extends StatefulWidget {
  final String purchaseId;

  const SubscriptionUsageLogsPage({super.key, required this.purchaseId});

  @override
  State<SubscriptionUsageLogsPage> createState() =>
      _SubscriptionUsageLogsPageState();
}

class _SubscriptionUsageLogsPageState extends State<SubscriptionUsageLogsPage> {
  final List<SubscriptionUsageLogModel> _logs = [];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch({bool append = false}) async {
    setState(() => _loading = true);
    try {
      final r = await sl<GetSubscriptionUsageLogsUseCase>()(
        widget.purchaseId,
        page: _page,
      );
      setState(() {
        if (append) {
          _logs.addAll(r.logs);
        } else {
          _logs
            ..clear()
            ..addAll(r.logs);
        }
        _totalPages = r.totalPages;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const _TopBar(),
              Expanded(
                child: _loading && _logs.isEmpty
                    ? const _TurnstileLoader()
                    : _logs.isEmpty
                    ? _buildEmptyState()
                    : _buildList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // An idle turnstile counter showing zero visits.
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: _card(radius: 26),
              child: Column(
                children: [
                  const Text('🚪', style: TextStyle(fontSize: 40))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: -0.03, end: 0.03, duration: 1300.ms),
                  const SizedBox(height: 10),
                  const _Odometer(value: '000'),
                ],
              ),
            ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 22),
            Text(
              'no_usage_logs_yet'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'usage_logs_description'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _brown,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    final lang = context.locale.languageCode;
    final today = _day(DateTime.now());
    final hasMore = _page < _totalPages;

    // Flatten into day headers + log rows (logs keep their API order).
    final items = <Object>[];
    DateTime? lastDay;
    for (var i = 0; i < _logs.length; i++) {
      final d = _day(_logs[i].createdAt);
      if (d != lastDay) {
        items.add(d);
        lastDay = d;
      }
      items.add(i);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      itemCount: items.length + 3,
      itemBuilder: (context, i) {
        if (i == 0) {
          return _CounterHeader(logs: _logs, hasMore: hasMore)
              .animate()
              .fadeIn(duration: 300.ms)
              .scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1));
        }
        if (i == 1) {
          return _HeatStrip(
            logs: _logs,
          ).animate(delay: 100.ms).fadeIn(duration: 300.ms);
        }
        if (i == items.length + 2) {
          if (_page >= _totalPages) return const SizedBox(height: 40);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: GestureDetector(
                onTap: () {
                  _page++;
                  _fetch(append: true);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _ember.first, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loading)
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _ember.last,
                          ),
                        )
                      else
                        Icon(Iconsax.clock, size: 18, color: _ember.last),
                      const SizedBox(width: 8),
                      Text(
                        'load_more'.tr(),
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _ember.last,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final item = items[i - 2];
        if (item is DateTime) {
          return _DayHeader(
            label: item == today
                ? 'today'.tr()
                : '${item.day} ${DateFormat('MMMM', lang).format(item)}',
          );
        }
        final index = item as int;
        return _TurnstileRow(
              log: _logs[index],
              number: index + 1,
              first: i - 2 == 0 || items[i - 3] is DateTime,
              last: i - 2 == items.length - 1 || items[i - 1] is DateTime,
            )
            .animate()
            .fadeIn(duration: 350.ms, delay: ((index % 10) * 45).ms)
            .slideX(begin: 0.06, end: 0);
      },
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
              'subscription_usage_logs'.tr(),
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
          const Text('🎟️', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -3, end: 3, duration: 1100.ms),
        ],
      ),
    );
  }
}

class _TurnstileLoader extends StatelessWidget {
  const _TurnstileLoader();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🎟️', style: TextStyle(fontSize: 44))
              .animate(onPlay: (c) => c.repeat())
              .rotate(begin: 0, end: 1, duration: 1400.ms),
          const SizedBox(height: 16),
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
// Turnstile counter header
// ---------------------------------------------------------

/// Mechanical counter digits, each on its own little drum.
class _Odometer extends StatelessWidget {
  const _Odometer({required this.value, this.suffix});

  final String value;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < value.length; i++)
            Container(
                  width: 34,
                  height: 46,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, _cream, Colors.white],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _peach, width: 1.5),
                  ),
                  child: Text(
                    value[i],
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: value[i] == '0' && i < value.length - 1
                          ? _brown.withValues(alpha: 0.35)
                          : _ink,
                    ),
                  ),
                )
                .animate(delay: (90 * i).ms)
                .slideY(begin: -0.5, end: 0, duration: 380.ms)
                .fadeIn(duration: 260.ms),
          if (suffix != null) ...[
            const SizedBox(width: 4),
            Text(
              suffix!,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _ember.last,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CounterHeader extends StatelessWidget {
  const _CounterHeader({required this.logs, required this.hasMore});

  final List<SubscriptionUsageLogModel> logs;

  /// More pages exist, so the count shown is a lower bound.
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    final used = logs.fold<double>(0, (s, l) => s + l.deductedHours);
    final latest = logs.reduce(
      (a, b) => b.createdAt.isAfter(a.createdAt) ? b : a,
    );
    final count = logs.length.toString().padLeft(3, '0');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: _card(radius: 26),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: 6,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: _ember),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              children: [
                Text(
                  'usage_checkins'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
                const SizedBox(height: 10),
                _Odometer(value: count, suffix: hasMore ? '+' : null),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        emoji: '⏳',
                        label: 'usage_hours_used'.tr(),
                        value: '${_hrs(used)} ${'hours'.tr()}',
                        color: _ember.last,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStat(
                        emoji: '🔋',
                        label: 'subscriptions_remaining_hours'.tr(),
                        value:
                            '${_hrs(latest.remainingHoursAfter)} ${'hours'.tr()}',
                        color: _green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.emoji,
    required this.label,
    required this.value,
    required this.color,
  });

  final String emoji;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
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
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: color,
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
// Heat strip
// ---------------------------------------------------------

/// Last [_stripDays] days as a row of cells; the more hours used that day,
/// the hotter (more ember) the cell.
class _HeatStrip extends StatelessWidget {
  const _HeatStrip({required this.logs});

  final List<SubscriptionUsageLogModel> logs;

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final perDay = <DateTime, double>{};
    for (final l in logs) {
      final d = _day(l.createdAt);
      perDay[d] = (perDay[d] ?? 0) + l.deductedHours;
    }

    // End on today, unless every visit is older than the strip; then end on
    // the newest visit so the strip still shows something.
    final newest = perDay.keys.reduce((a, b) => a.isAfter(b) ? a : b);
    final anchor = today.difference(newest).inDays >= _stripDays
        ? newest
        : today;
    final days = [
      for (var i = _stripDays - 1; i >= 0; i--)
        DateTime(anchor.year, anchor.month, anchor.day - i),
    ];
    final peak = days.map((d) => perDay[d] ?? 0).fold<double>(0, math.max);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'usage_activity'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Oldest day sits at the start edge, today at the end edge.
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: _HeatCell(
                    day: days[i],
                    hours: perDay[days[i]] ?? 0,
                    peak: peak,
                    isToday: days[i] == today,
                    index: i,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({
    required this.day,
    required this.hours,
    required this.peak,
    required this.isToday,
    required this.index,
  });

  final DateTime day;
  final double hours;
  final double peak;
  final bool isToday;
  final int index;

  @override
  Widget build(BuildContext context) {
    final heat = peak <= 0 ? 0.0 : (hours / peak).clamp(0.0, 1.0);
    final Color fill = hours <= 0
        ? _cream
        : Color.lerp(_sun, _ember.last, heat)!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 0.55,
            child:
                Container(
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(6),
                        border: isToday
                            ? Border.all(color: _ink, width: 1.5)
                            : (hours <= 0
                                  ? Border.all(color: _peach, width: 1)
                                  : null),
                      ),
                    )
                    .animate(delay: (30 * index).ms)
                    .fadeIn(duration: 220.ms)
                    .scaleY(
                      begin: 0.3,
                      end: 1,
                      alignment: Alignment.bottomCenter,
                    ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${day.day}',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 10,
                fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
                color: isToday ? _ink : _brown.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// Visit log
// ---------------------------------------------------------

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1.5, color: _peach)),
        ],
      ),
    );
  }
}

/// One pass through the turnstile: clock time + click number on the rail,
/// and a card with the hours taken and the balance before → after.
class _TurnstileRow extends StatelessWidget {
  const _TurnstileRow({
    required this.log,
    required this.number,
    required this.first,
    required this.last,
  });

  final SubscriptionUsageLogModel log;
  final int number;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(log.createdAt);
    final before = log.remainingHoursBefore;
    final after = log.remainingHoursAfter;
    final ratio = before <= 0 ? 0.0 : (after / before).clamp(0.0, 1.0);
    final staff = log.staffName?.trim();
    final notes = log.notes;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Time + counter number.
          SizedBox(
            width: 58,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  Text(
                    time,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _peach,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#${number.toString().padLeft(3, '0')}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: _brown,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Rail with a click marker.
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  color: first ? Colors.transparent : _peach,
                ),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: _ember),
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 3,
                    color: last ? Colors.transparent : _peach,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: _card(radius: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: _ember),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '−${_hrs(log.deductedHours)} ${'hours'.tr()}',
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (staff != null && staff.isNotEmpty)
                        Flexible(
                          flex: 3,
                          child: Text(
                            '👤 $staff',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _brown,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Balance before → after with a mini gauge.
                  Row(
                    children: [
                      _Balance(
                        label: 'remaining_before'.tr(),
                        value: _hrs(before),
                        muted: true,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              height: 7,
                              child: Stack(
                                children: [
                                  Container(color: _peach),
                                  FractionallySizedBox(
                                    alignment: AlignmentDirectional.centerStart,
                                    widthFactor: ratio,
                                    child: Container(color: _green),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      _Balance(
                        label: 'remaining_after'.tr(),
                        value: _hrs(after),
                      ),
                    ],
                  ),
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _sun.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '📝 $notes',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                          height: 1.5,
                        ),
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

class _Balance extends StatelessWidget {
  const _Balance({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: _brown,
          ),
        ),
        Text(
          '$value ${'hours'.tr()}',
          style: TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: muted ? _brown : _green,
          ),
        ),
      ],
    );
  }
}
