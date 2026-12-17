// My EventRequests Page - Presentation Layer
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';

import '../../../auth/di/auth_injection.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../domain/entities/event_request_entity.dart';
import '../../domain/entities/event_request_status.dart';
import '../cubit/event_request_cubit.dart';
import '../cubit/event_request_state.dart';
import '../widgets/event_request_card.dart';
import 'event_request_details_page.dart';

const _party = [Color(0xFFFF5CAB), Color(0xFFFF6A00)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

enum _Filter { all, inProgress, confirmed }

class MyEventRequestsPage extends StatelessWidget {
  const MyEventRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<EventRequestCubit>()..getRequests(),
      child: const _MyEventRequestsView(),
    );
  }
}

class _MyEventRequestsView extends StatefulWidget {
  const _MyEventRequestsView();

  @override
  State<_MyEventRequestsView> createState() => _MyEventRequestsViewState();
}

class _MyEventRequestsViewState extends State<_MyEventRequestsView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  )..repeat();

  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  bool _matches(EventRequestEntity r) {
    final stage = eventRequestStage(r.status);
    return switch (_filter) {
      _Filter.all => true,
      _Filter.inProgress => stage >= 0 && stage < 3,
      _Filter.confirmed => stage == 3,
    };
  }

  void _open(EventRequestEntity r) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventRequestDetailsPage(requestId: r.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _cream,
        body: BlocBuilder<EventRequestCubit, EventRequestState>(
          builder: (context, state) {
            final requests = state is EventRequestsLoaded
                ? state.requests
                : const <EventRequestEntity>[];
            final visible = requests.where(_matches).toList();

            return RefreshIndicator(
              onRefresh: () async {
                HapticFeedback.mediumImpact();
                context.read<EventRequestCubit>().getRequests();
              },
              color: _party.last,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildHeader(
                      state is EventRequestsLoaded ? requests : null,
                    ),
                  ),
                  if (state is EventRequestsLoading ||
                      state is! EventRequestsLoaded &&
                          state is! EventRequestsError)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: _party.first,
                        ),
                      ),
                    )
                  else if (state is EventRequestsError)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _ErrorState(
                        message: state.message,
                        onRetry: () {
                          HapticFeedback.mediumImpact();
                          context.read<EventRequestCubit>().getRequests();
                        },
                      ),
                    )
                  else if (requests.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyState(),
                    )
                  else ...[
                    SliverToBoxAdapter(child: _buildFilters(requests)),
                    if (visible.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 80),
                          child: Center(
                            child: Text(
                              'no_requests'.tr(),
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: _brown,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        sliver: SliverList.separated(
                          itemCount: visible.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, i) =>
                              EventRequestCard(
                                    key: ValueKey(visible[i].id),
                                    request: visible[i],
                                    onTap: () => _open(visible[i]),
                                  )
                                  .animate()
                                  .fadeIn(delay: (70 * i).ms, duration: 300.ms)
                                  .slideY(
                                    begin: 0.1,
                                    delay: (70 * i).ms,
                                    curve: Curves.easeOutCubic,
                                  ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Pink-to-orange party banner with the totals.
  Widget _buildHeader(List<EventRequestEntity>? requests) {
    final top = MediaQuery.paddingOf(context).top;
    final awaiting = requests
        ?.where(
          (r) =>
              r.status == EventRequestStatus.quoted ||
              r.status == EventRequestStatus.invoiced,
        )
        .length;
    final confirmed = requests
        ?.where((r) => eventRequestStage(r.status) == 3)
        .length;

    return Container(
      padding: EdgeInsets.fromLTRB(16, top + 8, 16, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: _party,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _confetti,
              builder: (_, _) =>
                  CustomPaint(painter: PlayfulConfettiPainter(_confetti.value)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                      // Material arrows mirror themselves in RTL.
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Text('🎈', style: TextStyle(fontSize: 30))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: -4, end: 4, duration: 1400.ms)
                      .rotate(begin: -0.04, end: 0.04, duration: 1400.ms),
                  const SizedBox(width: 4),
                  const Text('🎉', style: TextStyle(fontSize: 26))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: 0.05, end: -0.05, duration: 900.ms),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'event_requests'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _HeaderStat(
                      value: requests?.length,
                      label: 'all'.tr(),
                      icon: Iconsax.document_text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeaderStat(
                      value: awaiting,
                      label: 'event_requests_awaiting_payment'.tr(),
                      icon: Iconsax.wallet_3,
                      highlight: (awaiting ?? 0) > 0,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeaderStat(
                      value: confirmed,
                      label: 'confirmed'.tr(),
                      icon: Iconsax.tick_circle,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(List<EventRequestEntity> requests) {
    Widget chip(_Filter f, String label, IconData icon) {
      final selected = _filter == f;
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _filter = f);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? _ink : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? _ink : _peach, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: selected ? _sun : _brown),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : _ink,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        children: [
          chip(_Filter.all, 'all'.tr(), Iconsax.element_3),
          const SizedBox(width: 8),
          chip(
            _Filter.inProgress,
            'event_requests_in_progress'.tr(),
            Iconsax.timer_1,
          ),
          const SizedBox(width: 8),
          chip(_Filter.confirmed, 'confirmed'.tr(), Iconsax.tick_circle),
        ],
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({
    required this.value,
    required this.label,
    required this.icon,
    this.highlight = false,
  });

  final int? value;
  final String label;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: highlight ? Colors.white : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 15,
                color: highlight ? _party.last : Colors.white,
              ),
              const Spacer(),
              Text(
                value == null ? '–' : '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: highlight ? _party.last : Colors.white,
                  height: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: highlight ? _ink : Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _peach, width: 2),
                ),
                alignment: Alignment.center,
                child: const Text('🎂', style: TextStyle(fontSize: 54)),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1200.ms),
          const SizedBox(height: 22),
          Text(
            'no_requests'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'start_by_creating_special_request'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _brown,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _sun.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Iconsax.building_4, size: 16, color: _ink),
                const SizedBox(width: 6),
                Text(
                  'tap_below_to_start'.tr(),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              color: const Color(0xFFE11D48).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.warning_2,
              size: 42,
              color: Color(0xFFE11D48),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'oops_something_went_wrong'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _brown,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _party),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Iconsax.refresh, size: 17, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    'retry'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontWeight: FontWeight.w900,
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
