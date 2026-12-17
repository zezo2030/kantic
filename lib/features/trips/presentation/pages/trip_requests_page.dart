import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../di/trips_injection.dart' as trips_di;
import '../../domain/entities/school_trip_request_entity.dart';
import '../../domain/entities/trip_request_status.dart';
import '../cubit/trip_requests_cubit.dart';
import '../cubit/trip_requests_state.dart';
import '../widgets/trip_request_card.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

int _daysUntil(SchoolTripRequestEntity r) =>
    _day(r.preferredDate).difference(_day(DateTime.now())).inDays;

bool _isUpcoming(SchoolTripRequestEntity r) {
  switch (r.status) {
    case TripRequestStatus.completed:
    case TripRequestStatus.cancelled:
    case TripRequestStatus.rejected:
      return false;
    default:
      return _daysUntil(r) >= 0;
  }
}

DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

class TripRequestsPage extends StatefulWidget {
  const TripRequestsPage({super.key});

  @override
  State<TripRequestsPage> createState() => _TripRequestsPageState();
}

class _TripRequestsPageState extends State<TripRequestsPage> {
  late final TripRequestsCubit _cubit;
  DateTime? _month;

  @override
  void initState() {
    super.initState();
    _cubit = trips_di.sl<TripRequestsCubit>();
    _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _pickPreferredDateFilter() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final initial = _cubit.state.dateFilter ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _month = null);
      _cubit.setPreferredDateFilter(picked);
    }
  }

  void _open(SchoolTripRequestEntity r) {
    Navigator.pushNamed(context, '/school-trips/details', arguments: r);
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
            child: BlocBuilder<TripRequestsCubit, TripRequestsState>(
              builder: (context, state) {
                final all = state.visibleRequests;
                final next = (all.where(_isUpcoming).toList()
                      ..sort((a, b) =>
                          a.preferredDate.compareTo(b.preferredDate)))
                    .firstOrNull;

                final months = <DateTime, int>{};
                for (final r in all) {
                  final m = _monthOf(r.preferredDate);
                  months[m] = (months[m] ?? 0) + 1;
                }
                final monthKeys = months.keys.toList()
                  ..sort((a, b) => b.compareTo(a));
                final month =
                    _month != null && months.containsKey(_month) ? _month : null;

                final list = all
                    .where((r) =>
                        month == null || _monthOf(r.preferredDate) == month)
                    .where((r) => r != next || month != null)
                    .toList()
                  ..sort((a, b) => b.preferredDate.compareTo(a.preferredDate));

                return RefreshIndicator(
                  onRefresh: () => _cubit.load(forceRefresh: true),
                  color: _ember.last,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _TopBar(
                          total: state.requests.isEmpty ? null : all.length,
                          filterActive: state.dateFilter != null,
                          onCalendar: _pickPreferredDateFilter,
                        ),
                      ),
                      if (state.isLoading && state.requests.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (state.hasError && state.requests.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _ErrorState(
                            message: state.errorMessage ?? '',
                            onRetry: () => _cubit.load(forceRefresh: true),
                          ),
                        )
                      else if (all.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _EmptyState(
                            title: state.dateFilter != null
                                ? 'no_trips_for_selected_date'.tr()
                                : 'no_trip_requests'.tr(),
                            showHint: state.requests.isEmpty,
                            onClear: state.dateFilter != null
                                ? _cubit.clearPreferredDateFilter
                                : null,
                          ),
                        )
                      else ...[
                        if (state.dateFilter != null)
                          SliverToBoxAdapter(
                            child: _DateFilterPill(
                              date: state.dateFilter!,
                              onClear: _cubit.clearPreferredDateFilter,
                            ),
                          )
                        else if (monthKeys.length > 1)
                          SliverToBoxAdapter(
                            child: _MonthStrip(
                              months: monthKeys,
                              counts: months,
                              total: all.length,
                              selected: month,
                              onSelect: (m) {
                                HapticFeedback.selectionClick();
                                setState(() => _month = m);
                              },
                            ),
                          ),
                        if (next != null && month == null)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: _NextTripCard(
                                request: next,
                                onTap: () => _open(next),
                              ).animate().fadeIn(duration: 350.ms).scale(
                                    begin: const Offset(0.96, 0.96),
                                    end: const Offset(1, 1),
                                  ),
                            ),
                          ),
                        if (list.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _SectionTitle(
                              title: 'trips_all_requests'.tr(),
                              count: list.length,
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: TripRequestCard(
                                  request: list[i],
                                  onTap: () => _open(list[i]),
                                ),
                              )
                                  .animate(delay: (70 * i).ms)
                                  .fadeIn(duration: 300.ms)
                                  .slideX(begin: 0.06, end: 0),
                              childCount: list.length,
                            ),
                          ),
                        ),
                      ],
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
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.total,
    required this.filterActive,
    required this.onCalendar,
  });

  final int? total;
  final bool filterActive;
  final VoidCallback onCalendar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        children: [
          _RoundButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Text(
                  'school_trips_title'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                if (total != null)
                  Text(
                    'trips_requests_count'.tr(args: ['$total']),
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
          const SizedBox(width: 12),
          _RoundButton(
            icon: Iconsax.calendar_1,
            onTap: onCalendar,
            highlighted: filterActive,
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          gradient: highlighted ? const LinearGradient(colors: _ember) : null,
          color: highlighted ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: highlighted ? null : Border.all(color: _peach, width: 1.5),
        ),
        child: Icon(
          icon,
          size: 20,
          color: highlighted ? Colors.white : _ink,
        ),
      ),
    );
  }
}

/// Horizontal list of months that have trips, used as a filter.
class _MonthStrip extends StatelessWidget {
  const _MonthStrip({
    required this.months,
    required this.counts,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  final List<DateTime> months;
  final Map<DateTime, int> counts;
  final int total;
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget tile({
      required bool active,
      required String top,
      required String bottom,
      required VoidCallback onTap,
    }) {
      return GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 66,
          margin: const EdgeInsetsDirectional.only(end: 8),
          decoration: BoxDecoration(
            color: active ? _ink : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: active ? _ink : _peach, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                top,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: active ? _sun : _ink,
                ),
              ),
              Text(
                bottom,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white70 : _brown,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 62,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          tile(
            active: selected == null,
            top: 'all'.tr(),
            bottom: '$total',
            onTap: () => onSelect(null),
          ),
          for (final m in months)
            tile(
              active: selected == m,
              top: DateFormat.MMM('en').format(m).toUpperCase(),
              bottom: '${m.year} · ${counts[m]}',
              onTap: () => onSelect(m),
            ),
        ],
      ),
    );
  }
}

/// Big card for the closest upcoming trip.
class _NextTripCard extends StatelessWidget {
  const _NextTripCard({required this.request, required this.onTap});

  final SchoolTripRequestEntity request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final days = _daysUntil(r);
    final time = formatTripTime(r.preferredTime);
    final total = tripTotal(r);
    final paid = tripPaid(r);
    final (statusLabel, _) = tripStatusStyle(r.status);
    final dateLine = [
      DateFormat('EEE, d MMM', 'en').format(r.preferredDate),
      if (time != null) time,
    ].join('  ·  ');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: _ember,
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            PositionedDirectional(
              end: -26,
              bottom: -30,
              child: Transform.rotate(
                angle: -0.3,
                child: Icon(
                  Iconsax.teacher5,
                  size: 130,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ),
            Column(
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
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'trips_next_trip'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Countdown(days: days),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.schoolName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dateLine,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${r.studentsCount} ${'trip_students_short'.tr()}'
                            '${r.accompanyingAdults > 0 ? '  ·  ${r.accompanyingAdults} ${'trip_adults_short'.tr()}' : ''}',
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _sun,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (total != null && total > 0) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (paid / total).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'trip_paid_of'.tr(args: [
                      fmtTripMoney(paid),
                      '${fmtTripMoney(total)} ${'currency'.tr()}',
                    ]),
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final soon = days <= 1;
    return Container(
      width: 84,
      height: 84,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (soon)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                days <= 0 ? 'today'.tr() : 'tomorrow'.tr(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: _ember.last,
                ),
              ),
            )
          else ...[
            Text(
              '$days',
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 30,
                fontWeight: FontWeight.w900,
                height: 1,
                color: _ember.last,
              ),
            ),
            Text(
              'trip_days_left'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _brown,
              ),
            ),
          ],
        ],
      ),
    )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scale(
          begin: const Offset(1, 1),
          end: const Offset(1.05, 1.05),
          duration: 1100.ms,
        );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        children: [
          const Icon(Iconsax.note_2, size: 18, color: _ink),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '($count)',
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateFilterPill extends StatelessWidget {
  const _DateFilterPill({required this.date, required this.onClear});

  final DateTime date;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
          decoration: BoxDecoration(
            color: _ink,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Iconsax.calendar_1, size: 15, color: _sun),
              const SizedBox(width: 8),
              Text(
                DateFormat.yMMMd('en').format(date),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onClear,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 14,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.title,
    required this.showHint,
    this.onClear,
  });

  final String title;
  final bool showHint;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 20, 32, 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🎒', style: TextStyle(fontSize: 64))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 900.ms),
          const SizedBox(height: 18),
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
          if (showHint) ...[
            const SizedBox(height: 10),
            Text(
              'start_first_trip_request'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _brown,
                height: 1.5,
              ),
            ),
          ],
          if (onClear != null) ...[
            const SizedBox(height: 16),
            TextButton(
              onPressed: onClear,
              child: Text(
                'all'.tr(),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontWeight: FontWeight.w800,
                  color: _ember.last,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.warning_2,
              size: 40,
              color: Colors.redAccent,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ink,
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
