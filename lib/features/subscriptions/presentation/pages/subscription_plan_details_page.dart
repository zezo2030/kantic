import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/widgets/qr_scope_note.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../../core/widgets/reward_offer.dart';
import '../../../gift_orders/presentation/pages/gift_checkout_page.dart';
import '../../data/models/subscription_plan_model.dart';
import 'subscription_checkout_page.dart';
import '../../../home/presentation/widgets/price_tag_widget.dart';
import '../../../../core/navigation/login_gate.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

class SubscriptionPlanDetailsPage extends StatelessWidget {
  final SubscriptionPlanModel plan;

  const SubscriptionPlanDetailsPage({super.key, required this.plan});

  String _buildDurationLabel() {
    if (plan.durationMonths == 1) return 'monthly'.tr();
    if (plan.durationMonths == 12) return 'yearly'.tr();
    return '${plan.durationMonths} ${'months'.tr()}';
  }

  String _buildUsageModeLabel(BuildContext context) {
    switch (plan.usageMode) {
      case 'daily_unlimited':
        return 'daily_unlimited'.tr();
      case 'daily_limited':
        return 'subscription_usage_daily_limited'.tr();
      default:
        return 'flexible_total_hours'.tr();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.locale.languageCode == 'ar';
    final price =
        '${plan.price.toStringAsFixed(plan.price % 1 == 0 ? 0 : 2)} ${plan.currency.tr()}';

    // What the plan gives, each line earns a bouncing tick.
    final features = <_Feature>[
      _Feature(
        '⚡',
        'subscriptions_usage_mode'.tr(),
        _buildUsageModeLabel(context),
      ),
      if (plan.totalHours != null)
        _Feature(
          '⏳',
          'subscriptions_total_hours'.tr(),
          '${plan.totalHours!.toInt()} ${'hours'.tr()}',
        ),
      if (plan.dailyHoursLimit != null)
        _Feature(
          '☀️',
          'subscriptions_daily_limit'.tr(),
          '${plan.dailyHoursLimit!.toInt()} ${'hours'.tr()}',
        ),
      _Feature('📅', isAr ? 'الفترة' : 'Duration', _buildDurationLabel()),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _TopBar(title: 'subscription_plan_details'.tr()),
              ),
              SliverToBoxAdapter(
                child: _HeroBadge(
                  plan: plan,
                  duration: _buildDurationLabel(),
                  price: price,
                  priceLabel: isAr ? 'السعر النهائي' : 'Final Price',
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                sliver: SliverList.list(
                  children: [
                    _TitleRow(title: plan.title, giftable: plan.isGiftable),
                    DiscountedPriceRow(
                      branchId: plan.branchId,
                      productType: 'subscription',
                      productId: plan.id,
                      price: plan.price,
                      currency: plan.currency.tr(),
                    ),
                    RewardRulesBanner(
                      branchId: plan.branchId,
                      productType: 'subscription',
                      productId: plan.id,
                      padding: const EdgeInsets.only(top: 14),
                    ),
                    if (plan.qrScope != null) ...[
                      const SizedBox(height: 14),
                      QrScopeNote(scope: plan.qrScope!),
                    ],
                    const SizedBox(height: 22),
                    _Checklist(
                      title: 'subscription_plan_summary'.tr(),
                      features: features,
                    ),
                    if (plan.description != null &&
                        plan.description!.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _NoteCard(
                        emoji: '💬',
                        title: 'about_plan'.tr(),
                        body: plan.description!,
                        tint: Colors.white,
                      ),
                    ],
                    if (plan.termsAndConditions != null &&
                        plan.termsAndConditions!.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _NoteCard(
                        emoji: '📜',
                        title: 'terms_and_conditions'.tr(),
                        body: plan.termsAndConditions!,
                        tint: _peach.withValues(alpha: 0.45),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(context),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (plan.isGiftable) ...[
            Expanded(
              child: _PressButton(
                onTap: () => LoginGate.requireLogin(
                  context,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GiftCheckoutPage.forSubscription(plan),
                    ),
                  ),
                ),
                emoji: '🎁',
                label: 'gift_send_cta'.tr(),
                filled: false,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: _PressButton(
              onTap: () => LoginGate.requireLogin(
                context,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SubscriptionCheckoutPage(plan: plan),
                  ),
                ),
              ),
              emoji: '🚀',
              label: 'subscribe_now'.tr(),
              filled: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _Feature {
  const _Feature(this.emoji, this.title, this.value);

  final String emoji;
  final String title;
  final String value;
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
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
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

/// The plan picture framed like a prize, a scalloped rosette pinned on its
/// corner and a tilted price sticker slapped on the other.
class _HeroBadge extends StatelessWidget {
  const _HeroBadge({
    required this.plan,
    required this.duration,
    required this.price,
    required this.priceLabel,
  });

  final SubscriptionPlanModel plan;
  final String duration;
  final String price;
  final String priceLabel;

  @override
  Widget build(BuildContext context) {
    final hasImage = plan.imageUrl != null && plan.imageUrl!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: hasImage ? 230 : 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white, width: 5),
              boxShadow: [
                BoxShadow(
                  color: _ember.first.withValues(alpha: 0.18),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: hasImage
                  ? Hero(
                      tag: 'subscription_${plan.id}',
                      child: CachedNetworkImage(
                        imageUrl: resolveFileUrl(plan.imageUrl!),
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            const ColoredBox(color: _peach),
                        errorWidget: (context, url, error) =>
                            const _EmojiField(),
                      ),
                    )
                  : const _EmojiField(),
            ),
          ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06, end: 0),
          PositionedDirectional(
            top: -12,
            start: -6,
            child: _Rosette(label: duration),
          ),
          PositionedDirectional(
            bottom: -24,
            end: 4,
            child: _PriceSticker(label: priceLabel, price: price),
          ),
        ],
      ),
    );
  }
}

/// Fallback art when the plan has no picture.
class _EmojiField extends StatelessWidget {
  const _EmojiField();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_peach, Color(0xFFFFF1E0)],
        ),
      ),
      child: Center(
        child: const Text('🎟️', style: TextStyle(fontSize: 76))
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .rotate(begin: -0.03, end: 0.03, duration: 1400.ms),
      ),
    );
  }
}

/// Scalloped ember rosette with a crown and the plan length.
class _Rosette extends StatelessWidget {
  const _Rosette({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
          width: 96,
          height: 96,
          child: CustomPaint(
            painter: const _ScallopPainter(),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('👑', style: TextStyle(fontSize: 24)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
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
                ],
              ),
            ),
          ),
        )
        .animate()
        .scale(
          begin: const Offset(0.4, 0.4),
          end: const Offset(1, 1),
          delay: 200.ms,
          duration: 600.ms,
          curve: Curves.elasticOut,
        )
        .then()
        .shimmer(duration: 1200.ms, color: Colors.white54);
  }
}

class _ScallopPainter extends CustomPainter {
  const _ScallopPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const bumps = 14;
    final path = Path();
    for (var i = 0; i <= 360; i++) {
      final a = i * math.pi / 180;
      final rr = r * (0.9 + 0.1 * math.cos(bumps * a).abs());
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();

    canvas.drawShadow(path, _ember.last, 6, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _ember,
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sun-yellow price sticker, tilted as if slapped on by hand.
class _PriceSticker extends StatelessWidget {
  const _PriceSticker({required this.label, required this.price});

  final String label;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
          angle: -0.08,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            decoration: BoxDecoration(
              color: _sun,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: _ink.withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
                Text(
                  price,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        )
        .animate()
        .scale(
          begin: const Offset(1.6, 1.6),
          end: const Offset(1, 1),
          delay: 350.ms,
          duration: 450.ms,
          curve: Curves.easeOutBack,
        )
        .fadeIn(delay: 350.ms, duration: 200.ms);
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.title, required this.giftable});

  final String title;
  final bool giftable;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: _ink,
            height: 1.25,
          ),
        ),
        if (giftable) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎁', style: TextStyle(fontSize: 14)),
                const SizedBox(width: 6),
                Text(
                  'subscription_giftable'.tr(),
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
      ],
    ).animate().fadeIn(delay: 150.ms, duration: 300.ms);
  }
}

/// A white checklist; every perk gets a green tick that pops in one by one.
class _Checklist extends StatelessWidget {
  const _Checklist({required this.title, required this.features});

  final String title;
  final List<_Feature> features;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('✨', style: TextStyle(fontSize: 18)),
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
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < features.length; i++)
            _CheckRow(
              feature: features[i],
              index: i,
              last: i == features.length - 1,
            ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.feature,
    required this.index,
    required this.last,
  });

  final _Feature feature;
  final int index;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final delay = (300 + index * 140).ms;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: _peach, width: 1)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _green,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFDDF3E5), width: 3),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 18,
              color: Colors.white,
            ),
          ).animate().scale(
            begin: const Offset(0, 0),
            end: const Offset(1, 1),
            delay: delay,
            duration: 650.ms,
            curve: Curves.elasticOut,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.title,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  feature.value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
          Text(feature.emoji, style: const TextStyle(fontSize: 20)),
        ],
      ).animate().fadeIn(delay: delay, duration: 250.ms),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.emoji,
    required this.title,
    required this.body,
    required this.tint,
  });

  final String emoji;
  final String title;
  final String body;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _peach, width: 1.5),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 17)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              height: 1.8,
              fontWeight: FontWeight.w500,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded pill button that squishes on press.
class _PressButton extends StatefulWidget {
  const _PressButton({
    required this.onTap,
    required this.emoji,
    required this.label,
    required this.filled,
  });

  final VoidCallback onTap;
  final String emoji;
  final String label;
  final bool filled;

  @override
  State<_PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<_PressButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: widget.filled
                ? const LinearGradient(colors: _ember)
                : null,
            color: widget.filled ? null : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: widget.filled ? null : Border.all(color: _peach, width: 2),
            boxShadow: widget.filled
                ? [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(widget.emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: widget.filled ? Colors.white : _ink,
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
}
