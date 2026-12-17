import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/support_ticket_model.dart';
import '../cubit/support_cubit.dart';
import '../cubit/support_state.dart';
import '../widgets/support_helpers.dart';
import 'create_support_ticket_page.dart';
import 'support_detail_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Status light color for each ticket state.
Color _light(TicketStatus s) => switch (s) {
  TicketStatus.open => _sun,
  TicketStatus.inProgress => _ember.first,
  TicketStatus.waitingForCustomer => _ember.last,
  TicketStatus.resolved => _green,
  TicketStatus.closed => const Color(0xFFB9A58F),
};

String _categoryEmoji(TicketCategory c) => switch (c) {
  TicketCategory.booking => '🎟️',
  TicketCategory.payment => '💳',
  TicketCategory.technical => '🛠️',
  TicketCategory.complaint => '😟',
  TicketCategory.suggestion => '💡',
  TicketCategory.other => '💬',
};

class SupportListPage extends StatefulWidget {
  const SupportListPage({super.key});

  @override
  State<SupportListPage> createState() => _SupportListPageState();
}

class _SupportListPageState extends State<SupportListPage> {
  final ScrollController _scrollController = ScrollController();
  late final SupportCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = GetIt.instance<SupportCubit>();
    _cubit.loadTickets(refresh: true);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _cubit.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: _cubit,
          child: const CreateSupportTicketPage(),
        ),
      ),
    );
    if (created == true) {
      // Cubit already refreshed list; no extra action needed.
    }
  }

  void _openDetail(SupportTicketModel ticket) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SupportDetailPage(ticketId: ticket.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _cream,
          floatingActionButton: _NewTicketButton(onTap: _openCreate),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _TopBar(),
                Expanded(
                  child: BlocBuilder<SupportCubit, SupportState>(
                    builder: (context, state) {
                      if (state is SupportLoading) {
                        return Center(
                          child: CircularProgressIndicator(color: _ember.last),
                        );
                      }
                      if (state is SupportError) {
                        return _ErrorView(
                          message: state.message,
                          onRetry: () => _cubit.loadTickets(refresh: true),
                        );
                      }
                      if (state is SupportListLoaded) {
                        if (state.tickets.isEmpty) {
                          return _EmptyView(onCreate: _openCreate);
                        }
                        return RefreshIndicator(
                          color: _ember.last,
                          onRefresh: () => _cubit.loadTickets(refresh: true),
                          child: ListView.separated(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                            // Index 0 is the desk summary strip.
                            itemCount:
                                state.tickets.length +
                                1 +
                                (state.isLoadingMore ? 1 : 0),
                            separatorBuilder: (_, i) =>
                                SizedBox(height: i == 0 ? 16 : 10),
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return _DeskSummary(tickets: state.tickets);
                              }
                              final i = index - 1;
                              if (i >= state.tickets.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: _ember.last,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                );
                              }
                              final ticket = state.tickets[i];
                              return _TicketCard(
                                    ticket: ticket,
                                    onTap: () => _openDetail(ticket),
                                  )
                                  .animate(delay: (45 * math.min(i, 8)).ms)
                                  .fadeIn(duration: 260.ms)
                                  .slideX(begin: 0.05, end: 0);
                            },
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
              'support_my_tickets'.tr(),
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
          const Text('🎧', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 900.ms),
        ],
      ),
    );
  }
}

/// Inbox counters: one lit lamp per status that has tickets.
class _DeskSummary extends StatelessWidget {
  const _DeskSummary({required this.tickets});

  final List<SupportTicketModel> tickets;

  @override
  Widget build(BuildContext context) {
    final counts = <TicketStatus, int>{};
    for (final t in tickets) {
      counts[t.status] = (counts[t.status] ?? 0) + 1;
    }
    final present = TicketStatus.values.where((s) => counts[s] != null);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final s in present)
            Container(
              margin: const EdgeInsetsDirectional.only(end: 8),
              padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StatusLight(color: _light(s), size: 10),
                  const SizedBox(width: 6),
                  Text(
                    ticketStatusLabel(s),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _brown,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${counts[s]}',
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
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

/// Glowing status lamp; pulses when it needs the user's attention.
class _StatusLight extends StatelessWidget {
  const _StatusLight({required this.color, this.size = 12, this.pulse = false});

  final Color color;
  final double size;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size > 11 ? 2 : 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.6),
            blurRadius: size * 0.7,
            spreadRadius: 0.5,
          ),
        ],
      ),
    );
    if (!pulse) return dot;
    return dot
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scale(
          begin: const Offset(0.85, 0.85),
          end: const Offset(1.2, 1.2),
          duration: 700.ms,
        );
  }
}

/// One conversation row in the help-desk inbox.
class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onTap});

  final SupportTicketModel ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final light = _light(ticket.status);
    final needsYou = ticket.status == TicketStatus.waitingForCustomer;
    final faded = ticket.isClosed;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: needsYou ? _ember.first : _peach,
            width: needsYou ? 2 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: needsYou
                  ? _ember.first.withValues(alpha: 0.18)
                  : _brown.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar: category emoji with the status lamp on its corner.
            SizedBox(
              width: 50,
              height: 50,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: faded ? _cream : _peach.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      _categoryEmoji(ticket.category),
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: _StatusLight(
                      color: light,
                      size: 15,
                      pulse: needsYou,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ticket.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: faded ? _brown : _ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatTicketDate(
                          ticket.lastMessageAt ?? ticket.createdAt,
                        ),
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: needsYou ? _ember.last : _brown,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ticket.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _brown,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        ticketStatusLabel(ticket.status),
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Color.lerp(light, _ink, 0.25),
                        ),
                      ),
                      Text(
                        '  •  ',
                        style: TextStyle(
                          fontSize: 11,
                          color: _brown.withValues(alpha: 0.5),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          ticketCategoryLabel(ticket.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _brown,
                          ),
                        ),
                      ),
                      if (ticket.messages.isNotEmpty) ...[
                        const Spacer(),
                        const Icon(Iconsax.messages_2, size: 13, color: _brown),
                        const SizedBox(width: 3),
                        Text(
                          '${ticket.messages.length}',
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _brown,
                          ),
                        ),
                      ],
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

class _NewTicketButton extends StatelessWidget {
  const _NewTicketButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: _ember),
              borderRadius: BorderRadius.circular(27),
              boxShadow: [
                BoxShadow(
                  color: _ember.last.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('✍️', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(
                  'support_new_ticket'.tr(),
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
        )
        .animate()
        .fadeIn(delay: 200.ms, duration: 300.ms)
        .scale(begin: const Offset(0.8, 0.8), curve: Curves.easeOutBack);
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                  width: 120,
                  height: 120,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  child: const Text('📥', style: TextStyle(fontSize: 56)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: -5, end: 5, duration: 1100.ms),
            const SizedBox(height: 20),
            Text(
              'support_empty_title'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'support_empty_subtitle'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _brown,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 22),
            _NewTicketButton(onTap: onCreate),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📵', style: TextStyle(fontSize: 64))
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.04, end: 0.04, duration: 800.ms),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                onRetry();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'retry'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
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
}
