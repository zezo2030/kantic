import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/booking_model.dart';

const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _peach = Color(0xFFFFE3C7);

/// A tall admission ticket: colored head, a ring counting the days left,
/// a tear line and a barcode stub that opens the QR.
class HallTicketCardWidget extends StatelessWidget {
  final BookingModel booking;
  final VoidCallback onViewQr;
  final VoidCallback? onCopyId;

  const HallTicketCardWidget({
    super.key,
    required this.booking,
    required this.onViewQr,
    this.onCopyId,
  });

  int get _daysLeft =>
      booking.displayValidUntil.difference(DateTime.now()).inDays;

  bool get isUsable {
    final s = booking.displayTicketStatus.toLowerCase();
    if (s == 'used' || s == 'expired' || s == 'cancelled') return false;
    return booking.isOpenEnded || _daysLeft >= 0;
  }

  String _statusLabel() {
    final s = booking.displayTicketStatus.toLowerCase();
    if (s == 'used') return 'ticket_used'.tr();
    if (!booking.isOpenEnded && _daysLeft < 0) return 'expired'.tr();
    if (s == 'valid' || s == 'confirmed') return 'active'.tr();
    return s.tr();
  }

  List<Color> get _colors {
    if (!isUsable) return const [Color(0xFFC9B6A2), Color(0xFF8A6A4A)];
    return booking.isLoyaltyHallTicket
        ? const [Color(0xFFFFC23D), Color(0xFFFF8A00)]
        : const [Color(0xFFFF8A00), Color(0xFFE10000)];
  }

  /// Share of the validity window still remaining, 0..1.
  double get _remaining {
    if (booking.isOpenEnded) return 1;
    final total = booking.displayValidUntil
        .difference(booking.startTime)
        .inDays;
    if (total <= 0) return _daysLeft >= 0 ? 1 : 0;
    return (_daysLeft / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final copyId = booking.primaryTicketId.isNotEmpty
        ? booking.primaryTicketId
        : booking.id;
    final shortId = copyId.length > 8 ? copyId.substring(0, 8) : copyId;
    final accent = _colors.last;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Column(
          children: [
            _Head(
              colors: _colors,
              title: booking.branchDisplayName(lang),
              kind: booking.isLoyaltyHallTicket
                  ? 'my_hall_ticket_loyalty'.tr()
                  : 'my_hall_ticket_complimentary'.tr(),
              loyalty: booking.isLoyaltyHallTicket,
              status: _statusLabel(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 190),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: CustomPaint(
                              painter: _RingPainter(
                                progress: _remaining,
                                colors: _colors,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      booking.isOpenEnded
                                          ? '∞'
                                          : '${math.max(_daysLeft, 0)}',
                                      style: TextStyle(
                                        fontFamily: 'MontserratArabic',
                                        fontSize: 38,
                                        fontWeight: FontWeight.w900,
                                        color: accent,
                                        height: 1.1,
                                      ),
                                    ),
                                    Text(
                                      booking.isOpenEnded
                                          ? 'hall_ticket_open'.tr()
                                          : 'days_left'.tr(),
                                      style: const TextStyle(
                                        fontFamily: 'MontserratArabic',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: _brown,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (booking.isOpenEnded)
                      Text(
                        'hall_ticket_open_hint'.tr(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _brown,
                          height: 1.5,
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: _DateBox(
                              label: 'start_date'.tr(),
                              date: booking.startTime,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              Iconsax.arrow_left_2,
                              size: 16,
                              color: accent,
                              textDirection: Directionality.of(context),
                            ),
                          ),
                          Expanded(
                            child: _DateBox(
                              label: 'end_date'.tr(),
                              date: booking.displayValidUntil,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const _TearLine(),
            _Stub(
              id: copyId,
              shortId: shortId,
              accent: accent,
              onViewQr: onViewQr,
              onCopyId: onCopyId,
            ),
          ],
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({
    required this.colors,
    required this.title,
    required this.kind,
    required this.loyalty,
    required this.status,
  });

  final List<Color> colors;
  final String title;
  final String kind;
  final bool loyalty;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: colors,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              loyalty ? '⭐' : '🎪',
              style: const TextStyle(fontSize: 24),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        kind,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        status,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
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

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.date});

  final String label;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: kPlayfulCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            DateFormat('d MMM yyyy', 'en').format(date),
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dashed tear line with cream notches cut into both edges.
class _TearLine extends StatelessWidget {
  const _TearLine();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Transform.translate(
            offset: const Offset(-12, 0),
            child: const _Notch(),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final n = (c.maxWidth / 11).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    n,
                    (_) => Container(width: 5, height: 2, color: _peach),
                  ),
                );
              },
            ),
          ),
          Transform.translate(
            offset: const Offset(12, 0),
            child: const _Notch(),
          ),
        ],
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(
        color: kPlayfulCream,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _Stub extends StatelessWidget {
  const _Stub({
    required this.id,
    required this.shortId,
    required this.accent,
    required this.onViewQr,
    required this.onCopyId,
  });

  final String id;
  final String shortId;
  final Color accent;
  final VoidCallback onViewQr;
  final VoidCallback? onCopyId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
      child: Column(
        children: [
          GestureDetector(
            onTap: onCopyId == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onCopyId!();
                  },
            child: Column(
              children: [
                SizedBox(height: 34, child: _Barcode(seed: id)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '#$shortId',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: _brown,
                      ),
                    ),
                    if (onCopyId != null) ...[
                      const SizedBox(width: 4),
                      const Icon(Iconsax.copy, size: 13, color: _brown),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              onViewQr();
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Iconsax.scan_barcode, size: 20, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'show_qr'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 14,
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

/// Decorative barcode whose bars are derived from the ticket id.
class _Barcode extends StatelessWidget {
  const _Barcode({required this.seed});

  final String seed;

  @override
  Widget build(BuildContext context) {
    final rnd = math.Random(seed.hashCode);
    return LayoutBuilder(
      builder: (context, c) {
        final bars = <Widget>[];
        var used = 0.0;
        while (used < c.maxWidth - 8) {
          final w = 1.0 + rnd.nextInt(3);
          final gap = 1.5 + rnd.nextInt(3);
          if (used + w + gap > c.maxWidth) break;
          bars
            ..add(Container(width: w, color: _ink))
            ..add(SizedBox(width: gap));
          used += w + gap;
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: bars,
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 2);

    canvas.drawCircle(
      rect.center,
      arcRect.width / 2,
      Paint()
        ..color = _peach
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress <= 0) return;
    final paint = Paint()
      ..shader = SweepGradient(
        colors: [...colors, colors.first],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(arcRect, -math.pi / 2, 2 * math.pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.colors != colors;
}
