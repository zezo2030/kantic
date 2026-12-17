import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/di/auth_injection.dart';
import '../../data/models/subscription_purchase_model.dart';
import '../cubit/my_subscriptions_cubit.dart';
import '../widgets/plan_thumb.dart';
import 'subscription_details_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

// Keeps "/ 20" in order inside Arabic text.
final _ltrStart = String.fromCharCode(0x2066);
final _ltrEnd = String.fromCharCode(0x2069);

bool _isActive(SubscriptionPurchaseModel p) =>
    p.status.toLowerCase() == 'active' && !p.isExpired;

String _fmtHours(double v) =>
    v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

void _openDetails(BuildContext context, SubscriptionPurchaseModel p) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SubscriptionDetailsPage(purchaseId: p.id),
    ),
  );
}

class MySubscriptionsPage extends StatelessWidget {
  const MySubscriptionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<MySubscriptionsCubit>()..refresh(),
      child: const _MySubscriptionsView(),
    );
  }
}

/// Active plans as a swipeable deck of membership cards, then the rest as a
/// compact history list.
class _MySubscriptionsView extends StatelessWidget {
  const _MySubscriptionsView();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<MySubscriptionsCubit, MySubscriptionsState>(
            builder: (context, state) {
              final items = state is MySubscriptionsLoaded
                  ? state.items
                  : const <SubscriptionPurchaseModel>[];
              final active = items.where(_isActive).toList();
              final scheduled = items.where((p) => p.isScheduled).toList();
              final history = items
                  .where((p) => !_isActive(p) && !p.isScheduled)
                  .toList();

              return RefreshIndicator(
                onRefresh: () async =>
                    context.read<MySubscriptionsCubit>().refresh(),
                color: _ember.last,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _TopBar(
                        total: state is MySubscriptionsLoaded
                            ? items.length
                            : null,
                      ),
                    ),
                    if (state is MySubscriptionsLoading ||
                        state is MySubscriptionsInitial)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: _ember.first,
                          ),
                        ),
                      )
                    else if (state is MySubscriptionsError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ErrorState(
                          message: state.message,
                          onRetry: () =>
                              context.read<MySubscriptionsCubit>().refresh(),
                        ),
                      )
                    else if (items.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: active.isEmpty
                            ? const _NoActiveCard()
                            : _CardDeck(items: active),
                      ),
                      if (scheduled.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'subscriptions_scheduled'.tr(),
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _CountBubble(count: scheduled.length),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList.builder(
                            itemCount: scheduled.length,
                            itemBuilder: (context, i) => _HistoryRow(
                              purchase: scheduled[i],
                              first: i == 0,
                              last: i == scheduled.length - 1,
                            ),
                          ),
                        ),
                      ],
                      if (history.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                            child: Row(
                              children: [
                                Text(
                                  'subscriptions_history'.tr(),
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _CountBubble(count: history.length),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Divider(color: _peach, thickness: 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList.builder(
                            itemCount: history.length,
                            itemBuilder: (context, i) =>
                                _HistoryRow(
                                      purchase: history[i],
                                      first: i == 0,
                                      last: i == history.length - 1,
                                    )
                                    .animate()
                                    .fadeIn(
                                      delay: (50 * i).ms,
                                      duration: 300.ms,
                                    )
                                    .slideX(
                                      begin: 0.06,
                                      delay: (50 * i).ms,
                                      curve: Curves.easeOutCubic,
                                    ),
                          ),
                        ),
                      ],
                      if (state is MySubscriptionsLoaded &&
                          state.page < state.totalPages)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Center(
                              child: TextButton.icon(
                                onPressed: () => context
                                    .read<MySubscriptionsCubit>()
                                    .loadMore(),
                                icon: Icon(
                                  Iconsax.arrow_down_1,
                                  size: 16,
                                  color: _ember.last,
                                ),
                                label: Text(
                                  'load_more'.tr(),
                                  style: TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontWeight: FontWeight.w900,
                                    color: _ember.last,
                                  ),
                                ),
                              ),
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
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.total});

  final int? total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _peach, width: 1.5),
                boxShadow: const [
                  BoxShadow(color: _peach, offset: Offset(0, 3)),
                ],
              ),
              // Material arrows mirror themselves in RTL.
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'my_subscriptions'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.2,
                  ),
                ),
                // Underline swoosh.
                Container(
                  width: 54,
                  height: 5,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ),
          ),
          if (total != null) _CountBubble(count: total!, big: true),
        ],
      ),
    );
  }
}

class _CountBubble extends StatelessWidget {
  const _CountBubble({required this.count, this.big = false});

  final int count;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: big ? 44 : 28),
      padding: EdgeInsets.symmetric(
        horizontal: big ? 12 : 8,
        vertical: big ? 8 : 3,
      ),
      decoration: BoxDecoration(
        color: _sun,
        borderRadius: BorderRadius.circular(big ? 16 : 10),
        boxShadow: big
            ? [
                BoxShadow(
                  color: _sun.withValues(alpha: 0.5),
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: big ? 17 : 12.5,
          fontWeight: FontWeight.w900,
          color: _ink,
        ),
      ),
    );
  }
}

class _CardDeck extends StatefulWidget {
  const _CardDeck({required this.items});

  final List<SubscriptionPurchaseModel> items;

  @override
  State<_CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<_CardDeck> {
  final _controller = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return Column(
          children: [
            SizedBox(
              height: 222,
              child: PageView.builder(
                controller: _controller,
                itemCount: items.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    var delta = 0.0;
                    if (_controller.position.haveDimensions) {
                      delta = (_controller.page ?? 0) - i;
                    }
                    // Neighbours sit a little lower, smaller and tilted.
                    final t = delta.abs().clamp(0.0, 1.0);
                    return Transform.translate(
                      offset: Offset(0, 14 * t),
                      child: Transform.rotate(
                        angle: -0.04 * delta.clamp(-1.0, 1.0),
                        child: Transform.scale(
                          scale: 1 - 0.06 * t,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _MembershipCard(purchase: items[i]),
                  ),
                ),
              ),
            ),
            if (items.length > 1) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        gradient: i == _page
                            ? const LinearGradient(colors: _ember)
                            : null,
                        color: i == _page ? null : _peach,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ],
          ],
        )
        .animate()
        .fadeIn(duration: 400.ms)
        .slideY(begin: 0.08, duration: 500.ms, curve: Curves.easeOutCubic);
  }
}

/// Bank-card style plan: holder chip, title, hours ring and validity.
class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.purchase});

  final SubscriptionPurchaseModel purchase;

  @override
  Widget build(BuildContext context) {
    final total = purchase.totalHours;
    final remaining = purchase.remainingHours;
    final hasHours = total != null && total > 0 && remaining != null;
    final daysLeft = purchase.daysLeft;
    final until = purchase.endsAt == null
        ? '∞'
        : DateFormat('dd MMM yyyy', 'en').format(purchase.endsAt!);

    return GestureDetector(
      onTap: () => _openDetails(context, purchase),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF9A1F), Color(0xFFFF5E00), Color(0xFFE10000)],
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Diagonal sheen stripes.
            Positioned.fill(child: CustomPaint(painter: _StripesPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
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
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF22C55E),
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                      .animate(
                                        onPlay: (c) => c.repeat(reverse: true),
                                      )
                                      .fade(
                                        begin: 0.3,
                                        end: 1,
                                        duration: 800.ms,
                                      ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'active'.tr(),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            PlanThumb(
                              imageUrl: purchase.planImageUrl,
                              size: 44,
                              icon: Iconsax.medal_star5,
                              iconColor: Colors.white.withValues(alpha: 0.9),
                              background: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          purchase.planTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.3,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            _HolderAvatar(
                              name: purchase.holderName ?? purchase.planTitle,
                              imageUrl: purchase.holderImageUrl,
                              size: 34,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if ((purchase.holderName ?? '').isNotEmpty)
                                    Text(
                                      purchase.holderName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  Text(
                                    '${'valid_until'.tr()} $until',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _HoursRing(
                        value: hasHours
                            ? (remaining / total).clamp(0.0, 1.0)
                            : 1,
                        label: hasHours ? _fmtHours(remaining) : '∞',
                        caption: hasHours
                            ? '${'hours_left_short'.tr()}\n'
                                  '$_ltrStart/ ${_fmtHours(total)}$_ltrEnd'
                            : 'hours'.tr(),
                      ),
                      if (daysLeft != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _sun,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$daysLeft ${'days_left'.tr()}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                            ),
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

class _HoursRing extends StatelessWidget {
  const _HoursRing({
    required this.value,
    required this.label,
    required this.caption,
  });

  final double value;
  final String label;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => SizedBox(
        width: 104,
        height: 104,
        child: CustomPaint(
          painter: _RingPainter(v),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.2,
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

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(6);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = Colors.white.withValues(alpha: 0.22);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = _sun;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _StripesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (var x = -size.height; x < size.width; x += 46) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + 18, size.height)
        ..lineTo(x + 18 + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => false;
}

class _NoActiveCard extends StatelessWidget {
  const _NoActiveCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: CustomPaint(
        painter: _DashedBorderPainter(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(Iconsax.medal_star, color: _ember.first, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'no_active_subscription'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _brown,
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

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(26),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _brown.withValues(alpha: 0.35);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => false;
}

/// One past plan in the history list, with a tear-off date block for its end.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.purchase,
    required this.first,
    required this.last,
  });

  final SubscriptionPurchaseModel purchase;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final expired = purchase.isExpired;
    final date = purchase.endsAt ?? purchase.startedAt;
    final scheduled = purchase.isScheduled;
    final statusLabel = expired
        ? 'expired'.tr()
        : scheduled
        ? 'scheduled'.tr()
        : purchase.status;
    final statusColor = expired
        ? const Color(0xFFE11D48)
        : scheduled
        ? const Color(0xFF6366F1)
        : const Color(0xFFF59E0B);
    final total = purchase.totalHours;
    final remaining = purchase.remainingHours;
    final radius = BorderRadius.vertical(
      top: first ? const Radius.circular(24) : Radius.zero,
      bottom: last ? const Radius.circular(24) : Radius.zero,
    );

    return Material(
      color: Colors.white,
      borderRadius: radius,
      child: InkWell(
        onTap: () => _openDetails(context, purchase),
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border(
              left: const BorderSide(color: _peach, width: 2),
              right: const BorderSide(color: _peach, width: 2),
              top: first
                  ? const BorderSide(color: _peach, width: 2)
                  : BorderSide.none,
              bottom: BorderSide(color: _peach, width: last ? 2 : 1),
            ),
          ),
          child: Row(
            children: [
              // A scheduled plan has no dates yet.
              if (scheduled)
                const SizedBox(
                  width: 50,
                  child: Center(
                    child: Text('⏳', style: TextStyle(fontSize: 24)),
                  ),
                )
              else
                Container(
                  width: 50,
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _peach),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        color: _brown.withValues(alpha: 0.75),
                        child: Text(
                          DateFormat('MMM', 'en').format(date).toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          '${date.day}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 10),
              PlanThumb(
                imageUrl: purchase.planImageUrl,
                size: 44,
                icon: Iconsax.medal_star,
                iconColor: _ember.first,
                background: _cream,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      purchase.planTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if ((purchase.holderName ?? '').isNotEmpty) ...[
                          const Icon(
                            Iconsax.profile_circle,
                            size: 13,
                            color: _brown,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              purchase.holderName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _brown,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (total != null && remaining != null) ...[
                          const Icon(Iconsax.timer_1, size: 13, color: _brown),
                          const SizedBox(width: 3),
                          Text(
                            '${_fmtHours(remaining)}/${_fmtHours(total)}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _brown,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: statusColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Material arrows mirror themselves in RTL.
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: _brown,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HolderAvatar extends StatelessWidget {
  const _HolderAvatar({
    required this.name,
    required this.imageUrl,
    required this.size,
  });

  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fallback = Center(
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: size * 0.42,
          fontWeight: FontWeight.w900,
          color: _ember.last,
        ),
      ),
    );
    final url = imageUrl?.trim() ?? '';
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, color: _sun),
      child: ClipOval(
        child: ColoredBox(
          color: Colors.white,
          child: url.isEmpty
              ? fallback
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => fallback,
                  placeholder: (_, _) => fallback,
                ),
        ),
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
          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 180,
              height: 112,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _ember,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _StripesPainter()),
                  ),
                  Center(
                    child: Icon(
                      Iconsax.medal_star,
                      size: 46,
                      color: Colors.white.withValues(alpha: 0.95),
                    ),
                  ),
                ],
              ),
            ),
          ).animate().scaleXY(
            begin: 0.6,
            end: 1,
            duration: 600.ms,
            curve: Curves.elasticOut,
          ),
          const SizedBox(height: 26),
          Text(
            'no_active_subscription'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'subscriptions_empty_hint'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _brown,
              height: 1.5,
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
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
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
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                'retry'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
