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
import '../../data/models/offer_product_model.dart';
import '../utils/offer_addons_display.dart';
import 'offer_checkout_page.dart';
import '../../../home/presentation/widgets/price_tag_widget.dart';
import '../../../../core/navigation/login_gate.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

String _money(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

class OfferProductDetailsPage extends StatelessWidget {
  final OfferProductModel product;

  const OfferProductDetailsPage({super.key, required this.product});

  bool get _isTicket => product.offerCategory == 'ticket_based';

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: _TopBar()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: _Poster(product: product, isTicket: _isTicket),
                ),
              ),
              SliverToBoxAdapter(child: _buildHeadline()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: DiscountedPriceRow(
                    branchId: product.branchId,
                    productType: 'offer',
                    productId: product.id,
                    price: product.price,
                    currency: product.currency.tr(),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: RewardRulesBanner(
                  branchId: product.branchId,
                  productType: 'offer',
                  productId: product.id,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                ),
              ),
              if (product.qrScope != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: QrScopeNote(scope: product.qrScope!),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
                  child: _InfoTabs(product: product),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(context),
      ),
    );
  }

  /// Title and the quick facts printed under the poster.
  Widget _buildHeadline() {
    final facts = <(String, String)>[
      (_isTicket ? '🎟️' : '⏰', _isTicket ? 'ticket'.tr() : 'hours'.tr()),
      if (_isTicket && product.ticketConfig != null)
        ('🔢', _ticketCountSummary(product.ticketConfig!)),
      if (!_isTicket && product.hoursConfig != null)
        ('⌛', _hoursSummary(product.hoursConfig!)),
      if (product.isGiftable) ('🎁', 'subscription_giftable'.tr()),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.title,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: _ink,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < facts.length; i++)
                _FactChip(emoji: facts[i].$1, label: facts[i].$2)
                    .animate(delay: (80 * i).ms)
                    .fadeIn(duration: 260.ms)
                    .slideX(begin: 0.2, end: 0),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms, delay: 120.ms);
  }

  String _ticketCountSummary(Map<String, dynamic> tc) {
    final paid = tc['paidTicketCount'] ?? tc['ticketCount'];
    final free = tc['freeTicketCount'];
    final p = paid is num ? paid.toInt() : int.tryParse('$paid') ?? 0;
    final f = free is num ? free.toInt() : int.tryParse('$free') ?? 0;
    if (f > 0 && p > 0) {
      return '$p + $f ${'tickets'.tr()}';
    }
    final total = tc['totalGeneratedCount'];
    if (total is num && total.toInt() > 0) {
      return '${total.toInt()} ${'tickets'.tr()}';
    }
    if (p > 0) return '$p ${'tickets'.tr()}';
    return '0 ${'tickets'.tr()}';
  }

  String _hoursSummary(Map<String, dynamic> hc) {
    final total = hc['totalHours'] ?? hc['durationHours'];
    final bonus = hc['bonusHours'];
    final t = total is num ? total.toInt() : int.tryParse('$total') ?? 0;
    final b = bonus is num ? bonus.toInt() : int.tryParse('$bonus') ?? 0;
    if (b > 0 && t > 0) {
      return '$t + $b ${'hours'.tr()}';
    }
    if (t > 0) return '$t ${'hours'.tr()}';
    return '0 ${'hours'.tr()}';
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (product.isGiftable) ...[
            Expanded(
              child: _BarButton(
                emoji: '🎁',
                label: 'gift_send_cta'.tr(),
                filled: false,
                onTap: () => LoginGate.requireLogin(
                  context,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GiftCheckoutPage.forOffer(product),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: _BarButton(
              emoji: '🛒',
              label: 'buy_offer'.tr(),
              filled: true,
              onTap: () => LoginGate.requireLogin(
                context,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OfferCheckoutPage(product: product),
                  ),
                ),
              ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'offer_product_details'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('🖼️', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.04, end: 0.04, duration: 1200.ms),
        ],
      ),
    );
  }
}

/// The offer printed as a framed poster with a starburst price sticker
/// slapped onto its bottom corner.
class _Poster extends StatelessWidget {
  const _Poster({required this.product, required this.isTicket});

  final OfferProductModel product;
  final bool isTicket;

  @override
  Widget build(BuildContext context) {
    final hasImage = product.imageUrl != null && product.imageUrl!.isNotEmpty;
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [_peach, Color(0xFFFFD08A)],
        ),
      ),
      child: Center(
        child: Text(
          isTicket ? '🎟️' : '⏰',
          style: const TextStyle(fontSize: 84),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // White poster frame.
        Container(
          height: 300,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.16),
                blurRadius: 22,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Hero(
              tag: 'offer_${product.id}',
              child: SizedBox.expand(
                child: hasImage
                    ? CachedNetworkImage(
                        imageUrl: resolveFileUrl(product.imageUrl!),
                        fit: BoxFit.cover,
                        placeholder: (_, __) => fallback,
                        errorWidget: (_, __, ___) => fallback,
                      )
                    : fallback,
              ),
            ),
          ),
        ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.06, end: 0),
        PositionedDirectional(
          top: 20,
          start: 20,
          child: _PosterTag(
            emoji: isTicket ? '🎟️' : '⏰',
            label: isTicket ? 'ticket'.tr() : 'hours'.tr(),
          ),
        ),
        if (product.isGiftable)
          PositionedDirectional(
            top: 20,
            end: 20,
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                shape: BoxShape.circle,
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: const Text('🎁', style: TextStyle(fontSize: 18)),
            ),
          ),
        PositionedDirectional(
          bottom: -34,
          end: 6,
          child: _PriceSticker(
            price: _money(product.price),
            currency: product.currency.tr(),
          ),
        ),
      ],
    );
  }
}

class _PosterTag extends StatelessWidget {
  const _PosterTag({required this.emoji, required this.label});

  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Spiky ember starburst carrying the price; pops in then wobbles.
class _PriceSticker extends StatelessWidget {
  const _PriceSticker({required this.price, required this.currency});

  final String price;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
          width: 116,
          height: 116,
          child: CustomPaint(
            painter: _StarburstPainter(),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'price'.tr(),
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Text(
                        price,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    currency,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: _sun,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .animate()
        .scale(
          begin: const Offset(0.2, 0.2),
          end: const Offset(1, 1),
          delay: 260.ms,
          duration: 520.ms,
          curve: Curves.elasticOut,
        )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .rotate(begin: -0.035, end: 0.035, duration: 1600.ms);
  }
}

class _StarburstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const spikes = 14;
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final inner = outer * 0.8;
    final path = Path();
    for (var i = 0; i < spikes * 2; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / spikes;
      final p = c + Offset(r * math.cos(a), r * math.sin(a));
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
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.emoji, required this.label});

  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// About / add-ons / terms as pill tabs over one shared sheet.
class _InfoTabs extends StatefulWidget {
  const _InfoTabs({required this.product});

  final OfferProductModel product;

  @override
  State<_InfoTabs> createState() => _InfoTabsState();
}

class _InfoTabsState extends State<_InfoTabs> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final tabs = <(String, String, Widget Function())>[
      if (p.description != null && p.description!.isNotEmpty)
        ('📖', 'about_offer'.tr(), () => _Paragraph(text: p.description!)),
      if (p.includedAddOns.isNotEmpty)
        ('✨', 'add_ons'.tr(), () => _AddOnList(product: p)),
      if (p.termsAndConditions != null && p.termsAndConditions!.isNotEmpty)
        (
          '📜',
          'terms_and_conditions'.tr(),
          () => _Paragraph(text: p.termsAndConditions!, small: true),
        ),
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();
    final tab = _tab.clamp(0, tabs.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _tab = i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: i == tab
                          ? const LinearGradient(colors: _ember)
                          : null,
                      color: i == tab ? null : Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: i == tab ? Colors.transparent : _peach,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tabs[i].$1, style: const TextStyle(fontSize: 14)),
                        const SizedBox(width: 6),
                        Text(
                          tabs[i].$2,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: i == tab ? Colors.white : _brown,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 260),
            alignment: AlignmentDirectional.topStart,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: KeyedSubtree(key: ValueKey(tab), child: tabs[tab].$3()),
            ),
          ),
        ),
      ],
    ).animate().fadeIn(duration: 300.ms, delay: 200.ms);
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.text, this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: small ? 13.5 : 14.5,
          fontWeight: FontWeight.w500,
          height: 1.8,
          color: small ? _brown : _ink,
        ),
      ),
    );
  }
}

class _AddOnList extends StatelessWidget {
  const _AddOnList({required this.product});

  final OfferProductModel product;

  @override
  Widget build(BuildContext context) {
    final rows = product.includedAddOns;
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 18, color: _peach),
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, size: 18, color: _green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  offerAddOnLineLabel(rows[i]),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                    height: 1.35,
                  ),
                ),
              ),
              if (offerAddOnLineTotal(rows[i]) > 0)
                Text(
                  '${_money(offerAddOnLineTotal(rows[i]))} '
                  '${product.currency.tr()}',
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _ember.last,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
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
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: _ember) : null,
          color: filled ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: filled ? null : Border.all(color: _ember.first, width: 1.5),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: filled ? Colors.white : _ember.last,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
