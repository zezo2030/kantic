import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/gift_order_models.dart';
import '../../domain/repositories/gift_orders_repository.dart';
import '../../../booking/data/datasources/einvoice_api.dart';
import '../../../booking/presentation/widgets/einvoice_card.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Left-to-right isolate around times and phone numbers in Arabic lines.
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);

TextStyle _font(double size, FontWeight weight, Color color, {double? h}) =>
    TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: h,
    );

String _formatDate(BuildContext context, DateTime value) {
  final d = value.toLocal();
  final lang = context.locale.languageCode;
  return '${d.day} ${DateFormat('MMMM', lang).format(d)} ${d.year}'
      ' · $_lri${DateFormat('h:mm a', 'en').format(d)}$_pdi';
}

class GiftOrderDetailsPage extends StatefulWidget {
  const GiftOrderDetailsPage({super.key, required this.giftOrderId});

  final String giftOrderId;

  @override
  State<GiftOrderDetailsPage> createState() => _GiftOrderDetailsPageState();
}

class _GiftOrderDetailsPageState extends State<GiftOrderDetailsPage> {
  late final GiftOrdersRepository _repository;
  late Future<GiftOrderDetailsModel> _future;
  bool _claiming = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _repository = GetIt.instance<GiftOrdersRepository>();
    _future = _repository.getDetails(widget.giftOrderId);
  }

  Future<void> _reload() async {
    setState(() {
      _future = _repository.getDetails(widget.giftOrderId);
    });
  }

  Future<void> _claimGift(GiftOrderDetailsModel details) async {
    if (_claiming || !details.claimable) return;
    setState(() => _claiming = true);
    try {
      final result = await _repository.claimGift(details.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('gift_claimed_successfully'.tr())));

      if (result.finalAssetId != null) {
        if (result.finalAssetType == 'offer_booking') {
          Navigator.pushNamed(
            context,
            AppRoutes.offerBookingDetails,
            arguments: {'bookingId': result.finalAssetId},
          );
        } else if (result.finalAssetType == 'subscription_purchase') {
          Navigator.pushNamed(
            context,
            AppRoutes.subscriptionDetails,
            arguments: {'purchaseId': result.finalAssetId},
          );
        }
      }

      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => _claiming = false);
      }
    }
  }

  Future<void> _resendInvite(GiftOrderDetailsModel details) async {
    if (_resending) return;
    setState(() => _resending = true);
    try {
      await _repository.resendInvite(details.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('gift_invite_rescheduled'.tr())));
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => _resending = false);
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
                child: FutureBuilder<GiftOrderDetailsModel>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const _LoadingBox();
                    }

                    if (snapshot.hasError) {
                      return _ErrorState(
                        message: snapshot.error.toString(),
                        onRetry: _reload,
                      );
                    }

                    final details = snapshot.data;
                    if (details == null) {
                      return const SizedBox.shrink();
                    }

                    return _buildDetails(context, details);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context, GiftOrderDetailsModel details) {
    final phone = (details.recipientPhone ?? details.recipientPhoneMasked)
        ?.trim();
    final sender = details.senderDisplayName?.trim() ?? '';
    final claimedBy = details.claimedByDisplayName?.trim() ?? '';
    final message = (details.giftMessage ?? '').trim();

    return RefreshIndicator(
      onRefresh: _reload,
      color: _ember.last,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
        children: [
          _OpenedBox(giftType: details.giftType, status: details.giftStatus),
          const SizedBox(height: 14),
          _ContentsCard(
                title: details.sourceProductTitle,
                branch: details.branchName,
                total:
                    '${details.total.toStringAsFixed(details.total % 1 == 0 ? 0 : 2)} ${details.currency}',
                rows: [
                  _ContentRow(
                    emoji: '🎁',
                    label: 'gift_details_type'.tr(),
                    value: details.giftType == 'subscription'
                        ? 'subscriptions_plans_title'.tr()
                        : 'offer_products_title'.tr(),
                  ),
                  if (sender.isNotEmpty)
                    _ContentRow(
                      emoji: '🙋',
                      label: 'gift_sender_name'.tr(),
                      value: sender,
                    ),
                  if (phone != null)
                    _ContentRow(
                      emoji: '📱',
                      label: 'gift_recipient_phone'.tr(),
                      value: '$_lri$phone$_pdi',
                    ),
                  _ContentRow(
                    emoji: '💳',
                    label: 'payment_status'.tr(),
                    value: switch (details.paymentStatus) {
                      'paid' => 'paid'.tr(),
                      'pending' => 'pending'.tr(),
                      _ => details.paymentStatus,
                    },
                  ),
                  if (details.whatsappMessageStatus != null)
                    _ContentRow(
                      emoji: '💬',
                      label: 'gift_whatsapp_status'.tr(),
                      value: _mapWhatsappStatus(details.whatsappMessageStatus!),
                    ),
                  if (details.whatsappSentAt != null)
                    _ContentRow(
                      emoji: '📤',
                      label: 'gift_whatsapp_sent_at'.tr(),
                      value: _formatDate(context, details.whatsappSentAt!),
                    ),
                  if (details.createdAt != null)
                    _ContentRow(
                      emoji: '🗓️',
                      label: 'gift_sent_at'.tr(),
                      value: _formatDate(context, details.createdAt!),
                    ),
                  if (details.claimExpiresAt != null)
                    _ContentRow(
                      emoji: '⏳',
                      label: 'gift_claim_expires'.tr(),
                      value: _formatDate(context, details.claimExpiresAt!),
                    ),
                  if (details.claimedAt != null)
                    _ContentRow(
                      emoji: '✅',
                      label: 'gift_claimed_at'.tr(),
                      value: _formatDate(context, details.claimedAt!),
                    ),
                  if (claimedBy.isNotEmpty)
                    _ContentRow(
                      emoji: '🤝',
                      label: 'gift_claimed_by'.tr(),
                      value: claimedBy,
                    ),
                ],
              )
              .animate(delay: 450.ms)
              .fadeIn(duration: 350.ms)
              .slideY(begin: 0.08, end: 0),
          const SizedBox(height: 16),
          // الفاتورة الإلكترونية - للمُهدي فقط بعد الدفع
          if (details.viewerRole == 'sender' && details.paymentStatus == 'paid')
            EInvoiceCard(
              recordId: details.id,
              source: EInvoiceSource.giftOrder,
            ),
          if (message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _LetterCard(message: message, signature: sender)
                  .animate(delay: 600.ms)
                  .fadeIn(duration: 350.ms)
                  .slideY(begin: 0.12, end: 0),
            ),
          if (details.claimable) ...[
            const SizedBox(height: 22),
            _ActionButton(
              filled: true,
              busy: _claiming,
              icon: Iconsax.gift,
              label: _claiming
                  ? 'verifying_payment'.tr()
                  : 'gift_claim_now'.tr(),
              onTap: _claiming ? null : () => _claimGift(details),
            ),
          ],
          if (details.viewerRole == 'sender' &&
              details.paymentStatus == 'paid' &&
              details.giftStatus == 'pending_claim') ...[
            const SizedBox(height: 12),
            _ActionButton(
              filled: false,
              busy: _resending,
              icon: Iconsax.refresh,
              label: 'gift_resend_invite'.tr(),
              onTap: _resending ? null : () => _resendInvite(details),
            ),
          ],
        ],
      ),
    );
  }
}

String _mapWhatsappStatus(String status) {
  switch (status) {
    case 'sent':
      return 'gift_whatsapp_status_sent'.tr();
    case 'failed':
      return 'gift_whatsapp_status_failed'.tr();
    default:
      return 'gift_whatsapp_status_pending'.tr();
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
              'gift_details_title'.tr(),
              style: _font(24, FontWeight.w900, _ink),
            ),
          ),
          const Text('🎀', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 1000.ms),
        ],
      ),
    );
  }
}

/// An opened gift box: the lid lifted off at an angle, the bow still on it,
/// the gift popping out with sparkles and a status sticker on the side.
class _OpenedBox extends StatelessWidget {
  const _OpenedBox({required this.giftType, required this.status});

  final String giftType;
  final String status;

  @override
  Widget build(BuildContext context) {
    final inside = giftType == 'subscription' ? '💎' : '🎟️';
    final (label, color, emoji) = switch (status) {
      'claimed' => ('gift_status_claimed'.tr(), _green, '✅'),
      'cancelled' => ('gift_status_cancelled'.tr(), _ember.last, '🚫'),
      'expired' => ('gift_status_expired'.tr(), _brown, '⌛'),
      _ => ('gift_status_pending_claim'.tr(), _ember.first, '⏳'),
    };

    return SizedBox(
      height: 238,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Box body with the ribbon running down the front.
          Positioned(
            left: 56,
            right: 56,
            bottom: 0,
            height: 118,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _ember,
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(8),
                  bottom: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      width: 26,
                      color: _sun.withValues(alpha: 0.92),
                    ),
                  ),
                  // Dark mouth of the open box.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 16,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF9E1200).withValues(alpha: 0.55),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The gift rising out of the box.
          Positioned(
            left: 0,
            right: 0,
            bottom: 92,
            child: Center(
              child: Text(inside, style: const TextStyle(fontSize: 58))
                  .animate()
                  .moveY(
                    begin: 50,
                    end: 0,
                    delay: 350.ms,
                    duration: 600.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(delay: 350.ms, duration: 250.ms),
            ),
          ),
          // Lid, lifted and tipped back.
          PositionedDirectional(
            start: 30,
            top: 18,
            width: 170,
            child: Transform.rotate(angle: -0.32, child: _Lid())
                .animate()
                .moveY(
                  begin: 90,
                  end: 0,
                  duration: 650.ms,
                  curve: Curves.easeOutBack,
                )
                .fadeIn(duration: 200.ms),
          ),
          // Sparkles.
          for (final (dx, dy, size, delay) in const [
            (0.70, 40.0, 22.0, 500),
            (0.82, 96.0, 16.0, 800),
            (0.28, 120.0, 14.0, 650),
            (0.60, 4.0, 14.0, 950),
          ])
            Positioned(
              left: 0,
              right: 0,
              top: dy,
              child: Align(
                alignment: Alignment(dx * 2 - 1, 0),
                child: Text('✨', style: TextStyle(fontSize: size))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      delay: delay.ms,
                      begin: const Offset(0.5, 0.5),
                      end: const Offset(1.15, 1.15),
                      duration: 800.ms,
                    )
                    .fadeIn(delay: delay.ms),
              ),
            ),
          // Status sticker slapped on the corner.
          PositionedDirectional(
            end: 0,
            bottom: 26,
            child:
                Transform.rotate(
                      angle: 0.08,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: color, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.18),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(emoji, style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: _font(12, FontWeight.w900, color),
                            ),
                          ],
                        ),
                      ),
                    )
                    .animate(delay: 800.ms)
                    .scale(
                      begin: const Offset(1.6, 1.6),
                      end: const Offset(1, 1),
                      duration: 350.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(duration: 150.ms),
          ),
        ],
      ),
    );
  }
}

class _Lid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 78,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFF9A1F), Color(0xFFEF2A00)],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: _ember.last.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: Container(width: 26, color: _sun.withValues(alpha: 0.92)),
            ),
          ),
          const Positioned(
            top: 0,
            child: Text('🎀', style: TextStyle(fontSize: 44)),
          ),
        ],
      ),
    );
  }
}

/// The box's contents list: product, branch, one emoji line per fact and
/// the total on a peach strip at the bottom.
class _ContentsCard extends StatelessWidget {
  const _ContentsCard({
    required this.title,
    required this.branch,
    required this.total,
    required this.rows,
  });

  final String title;
  final String branch;
  final String total;
  final List<_ContentRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: _font(20, FontWeight.w900, _ink, h: 1.3),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('📍', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        branch,
                        textAlign: TextAlign.center,
                        style: _font(13, FontWeight.w700, _brown),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  rows[i],
                  if (i != rows.length - 1)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(start: 46),
                      child: Divider(height: 1, color: _peach),
                    ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: _peach.withValues(alpha: 0.45),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(26),
              ),
            ),
            child: Row(
              children: [
                const Text('💰', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'gift_total'.tr(),
                    style: _font(15, FontWeight.w900, _ink),
                  ),
                ),
                ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: _ember).createShader(r),
                  child: Text(
                    total,
                    style: _font(20, FontWeight.w900, Colors.white),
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

class _ContentRow extends StatelessWidget {
  const _ContentRow({
    required this.emoji,
    required this.label,
    required this.value,
  });

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _cream,
              shape: BoxShape.circle,
              border: Border.all(color: _peach),
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 15)),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Text(label, style: _font(13, FontWeight.w700, _brown)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: _font(13, FontWeight.w900, _ink, h: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gift message as a handwritten letter on ruled paper, taped in place.
class _LetterCard extends StatelessWidget {
  const _LetterCard({required this.message, required this.signature});

  final String message;
  final String signature;

  static const _line = 30.0;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.012,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF8),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _peach, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: _brown.withValues(alpha: 0.1),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: CustomPaint(
              painter: const _RuledPaperPainter(top: 58, gap: _line),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('💌', style: TextStyle(fontSize: 20)),
                        const SizedBox(width: 8),
                        Text(
                          'gift_message_title'.tr(),
                          style: _font(15, FontWeight.w900, _ember.last),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      style: _font(
                        17,
                        FontWeight.w700,
                        _ink,
                        h: _line / 17,
                      ).copyWith(fontStyle: FontStyle.italic),
                    ),
                    if (signature.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          '— $signature',
                          style: _font(
                            15,
                            FontWeight.w800,
                            _brown,
                          ).copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Washi tape holding the letter.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Transform.rotate(
                angle: -0.06,
                child: Container(
                  width: 86,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _sun.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(3),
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

class _RuledPaperPainter extends CustomPainter {
  const _RuledPaperPainter({required this.top, required this.gap});

  final double top;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _peach
      ..strokeWidth = 1.2;
    for (double y = top + gap; y < size.height - 8; y += gap) {
      canvas.drawLine(Offset(16, y), Offset(size.width - 16, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RuledPaperPainter oldDelegate) =>
      oldDelegate.top != top || oldDelegate.gap != gap;
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.filled,
    required this.busy,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool filled;
  final bool busy;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : _ink;
    final button = GestureDetector(
      onTap: onTap,
      child: Container(
        height: filled ? 58 : 54,
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: _ember) : null,
          color: filled ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: filled ? null : Border.all(color: _peach, width: 1.5),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: filled ? Colors.white : _ember.last,
                ),
              )
            else
              Icon(icon, size: 20, color: filled ? Colors.white : _ember.last),
            const SizedBox(width: 10),
            Text(label, style: _font(16, FontWeight.w900, fg)),
          ],
        ),
      ),
    );
    if (!filled || busy) return button;
    return button
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          delay: 1500.ms,
          duration: 1200.ms,
          color: Colors.white.withValues(alpha: 0.35),
        );
  }
}

class _LoadingBox extends StatelessWidget {
  const _LoadingBox();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🎁', style: TextStyle(fontSize: 58))
              .animate(onPlay: (c) => c.repeat())
              .shake(hz: 4, rotation: 0.08, duration: 700.ms)
              .then(delay: 500.ms),
          const SizedBox(height: 18),
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: _ember.last,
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
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🎁', style: TextStyle(fontSize: 44)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.03, end: 0.03, duration: 1000.ms),
            const SizedBox(height: 20),
            Text(
              'gift_details_error'.tr(),
              textAlign: TextAlign.center,
              style: _font(17, FontWeight.w900, _ink),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: _font(13, FontWeight.w600, _brown, h: 1.5),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 12,
                ),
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
                      style: _font(14, FontWeight.w800, Colors.white),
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
