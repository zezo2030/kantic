import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:iconsax/iconsax.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/di/auth_injection.dart';
import '../../../tickets/data/datasources/tickets_remote_datasource.dart';
import '../../data/models/booking_model.dart';
import '../cubit/my_hall_tickets_cubit.dart';
import '../widgets/hall_ticket_card_widget.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);

class MyHallTicketsPage extends StatelessWidget {
  const MyHallTicketsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<MyHallTicketsCubit>()..refresh(),
      child: const _MyHallTicketsView(),
    );
  }
}

class _MyHallTicketsView extends StatefulWidget {
  const _MyHallTicketsView();

  @override
  State<_MyHallTicketsView> createState() => _MyHallTicketsViewState();
}

class _MyHallTicketsViewState extends State<_MyHallTicketsView> {
  /// 0 = valid, 1 = ended; null until the user picks one.
  int? _tab;
  int _page = 0;
  PageController _pager = PageController(viewportFraction: 0.8);

  Future<void> _openQr(
    BuildContext context,
    TicketsRemoteDataSource tickets,
    String ticketId,
    String bookingId,
  ) async {
    var tid = ticketId;
    if (tid.isEmpty && bookingId.isNotEmpty) {
      try {
        final list = await tickets.getBookingTickets(bookingId);
        if (list.isNotEmpty) tid = list.first.id;
      } catch (_) {}
    }
    if (!context.mounted) return;
    if (tid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_qr_available'.tr())),
      );
      return;
    }
    try {
      final qr = await tickets.getTicketQr(tid);
      if (!context.mounted) return;
      if (qr.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('no_qr_available'.tr())),
        );
        return;
      }
      _showHallQrDialog(context, qr);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  void _showHallQrDialog(BuildContext context, String qr) {
    final Widget imageChild = qr.startsWith('data:image')
        ? _dataUrlImage(qr)
        : QrImageView(data: qr, version: QrVersions.auto, size: 210);

    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'my_qr_code'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'use_at_counter'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _brown,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _ember.first, width: 3),
                ),
                child: imageChild,
              )
                  .animate()
                  .scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1, 1),
                    duration: 300.ms,
                    curve: Curves.easeOutBack,
                  ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'close'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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

  Widget _dataUrlImage(String dataUrl) {
    final i = dataUrl.indexOf(',');
    if (i <= 0 || i >= dataUrl.length - 1) {
      return const SizedBox(width: 210, height: 210);
    }
    try {
      final bytes = base64Decode(dataUrl.substring(i + 1));
      return Image.memory(bytes, width: 210, height: 210, fit: BoxFit.contain);
    } catch (_) {
      return const SizedBox(width: 210, height: 210);
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _switchTab(int tab) {
    if (tab == _tab) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tab = tab;
      _page = 0;
      _pager.dispose();
      _pager = PageController(viewportFraction: 0.8);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tickets = sl<TicketsRemoteDataSource>();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          child: BlocBuilder<MyHallTicketsCubit, MyHallTicketsState>(
            builder: (context, state) {
              final all = state is MyHallTicketsLoaded
                  ? state.items
                  : const <BookingModel>[];
              final valid = all.where(_usable).toList();
              final ended = all.where((b) => !_usable(b)).toList();
              // Land on the ended tab only when nothing is valid.
              final tab = _tab ?? (valid.isEmpty && ended.isNotEmpty ? 1 : 0);
              final items = tab == 0 ? valid : ended;

              Widget body;
              if (state is MyHallTicketsLoading ||
                  state is MyHallTicketsInitial) {
                body = Center(
                  child: CircularProgressIndicator(color: _ember.last),
                );
              } else if (state is MyHallTicketsError) {
                body = _ErrorState(
                  message: state.message,
                  onRetry: () => context.read<MyHallTicketsCubit>().refresh(),
                );
              } else if (all.isEmpty) {
                body = const _EmptyState();
              } else {
                body = Column(
                  children: [
                    _TabSwitch(
                      selected: tab,
                      validCount: valid.length,
                      endedCount: ended.length,
                      onChanged: _switchTab,
                    ),
                    Expanded(
                      child: items.isEmpty
                          ? _EmptyTab(ended: tab == 1)
                          : _Carousel(
                              key: ValueKey(tab),
                              controller: _pager,
                              items: items,
                              onPageChanged: (i) => setState(() => _page = i),
                              cardFor: (b) => HallTicketCardWidget(
                                booking: b,
                                onViewQr: () => _openQr(
                                  context,
                                  tickets,
                                  b.primaryTicketId,
                                  b.id,
                                ),
                                onCopyId: () {
                                  final text = b.primaryTicketId.isNotEmpty
                                      ? b.primaryTicketId
                                      : b.id;
                                  Clipboard.setData(ClipboardData(text: text));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('id_copied'.tr())),
                                  );
                                },
                              ),
                            ),
                    ),
                    if (items.length > 1)
                      _PageCounter(
                        index: _page.clamp(0, items.length - 1),
                        total: items.length,
                        onStep: (d) => _pager.animateToPage(
                          (_page + d).clamp(0, items.length - 1),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    const SizedBox(height: 14),
                  ],
                );
              }

              return RefreshIndicator(
                color: _ember.last,
                onRefresh: () async =>
                    context.read<MyHallTicketsCubit>().refresh(),
                child: LayoutBuilder(
                  builder: (context, c) => CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: c.maxHeight,
                          child: Column(
                            children: [
                              const _TopBar(),
                              Expanded(child: body),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  bool _usable(BookingModel b) =>
      HallTicketCardWidget(booking: b, onViewQr: () {}).isUsable;
}

/// Swipeable row of tickets; the side ones shrink and tilt away.
class _Carousel extends StatelessWidget {
  const _Carousel({
    super.key,
    required this.controller,
    required this.items,
    required this.onPageChanged,
    required this.cardFor,
  });

  final PageController controller;
  final List<BookingModel> items;
  final ValueChanged<int> onPageChanged;
  final Widget Function(BookingModel) cardFor;

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: controller,
      itemCount: items.length,
      onPageChanged: (i) {
        HapticFeedback.selectionClick();
        onPageChanged(i);
      },
      itemBuilder: (context, i) => AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final page =
              controller.hasClients && controller.position.haveDimensions
                  ? controller.page ?? 0
                  : controller.initialPage.toDouble();
          final d = (i - page).clamp(-1.0, 1.0);
          return Transform.rotate(
            angle: d * 0.06,
            child: Transform.scale(scale: 1 - d.abs() * 0.12, child: child),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 18),
          child: cardFor(items[i]),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: 0.15, end: 0);
  }
}

class _TabSwitch extends StatelessWidget {
  const _TabSwitch({
    required this.selected,
    required this.validCount,
    required this.endedCount,
    required this.onChanged,
  });

  final int selected;
  final int validCount;
  final int endedCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String label, int count) {
      final on = selected == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            height: 44,
            decoration: BoxDecoration(
              gradient: on ? const LinearGradient(colors: _ember) : null,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: on ? Colors.white : _brown,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: on ? Colors.white : _peach,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: on ? _ember.last : _brown,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        children: [
          tab(0, 'tickets_tab_valid'.tr(), validCount),
          tab(1, 'tickets_tab_ended'.tr(), endedCount),
        ],
      ),
    );
  }
}

/// "3 / 25" with arrows to step through the carousel.
class _PageCounter extends StatelessWidget {
  const _PageCounter({
    required this.index,
    required this.total,
    required this.onStep,
  });

  final int index;
  final int total;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, int step, bool enabled) => GestureDetector(
          onTap: enabled ? () => onStep(step) : null,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: enabled ? Colors.white : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Icon(icon, size: 18, color: enabled ? _ink : _peach),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          arrow(Icons.arrow_back_ios_new_rounded, -1, index > 0),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${index + 1} / $total',
                  textDirection: ui.TextDirection.ltr,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: (index + 1) / total),
                      duration: const Duration(milliseconds: 300),
                      builder: (context, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 5,
                        backgroundColor: _peach,
                        color: _ember.first,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          arrow(Icons.arrow_forward_ios_rounded, 1, index < total - 1),
        ],
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.ended});

  final bool ended;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(ended ? '✨' : '🎫', style: const TextStyle(fontSize: 46)),
          const SizedBox(height: 10),
          Text(
            ended ? 'tickets_no_ended'.tr() : 'my_hall_tickets_empty'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
            child: Column(
              children: [
                Text(
                  'my_hall_tickets'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.2,
                  ),
                ),
                Text(
                    'tickets_swipe_hint'.tr(),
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
          SizedBox(
            width: 44,
            child: const Text(
              '🎟️',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 30),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.05, end: 0.05, duration: 1200.ms),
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
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Two blank tickets fanned out.
          SizedBox(
            width: 200,
            height: 170,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < 2; i++)
                  Transform.rotate(
                    angle: i == 0 ? -0.18 : 0.08,
                    child: Container(
                      width: 100,
                      height: 150,
                      decoration: BoxDecoration(
                        color: i == 1 ? Colors.white : _peach,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _peach, width: 2),
                      ),
                      child: i == 1
                          ? const Center(
                              child: Icon(
                                Iconsax.ticket,
                                size: 36,
                                color: _brown,
                              ),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 1100.ms),
          const SizedBox(height: 22),
          Text(
            'my_hall_tickets_empty'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _brown,
              height: 1.6,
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
