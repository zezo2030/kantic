import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:iconsax/iconsax.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/offer_ticket_model.dart';

// A big scannable pass: the QR sits on a bright white stage under slowly
// turning spotlight rays, so it reads well at the gate.

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);
const _amber = Color(0xFFB07800);

/// "14 أبريل 2026 · 18:30" with Western digits and an LTR clock.
String _stamp(DateTime d, String lang) =>
    '${d.day} ${DateFormat('MMMM', lang).format(d)} ${d.year} · '
    '\u2066${DateFormat('HH:mm', 'en').format(d)}\u2069';

class OfferTicketPage extends StatefulWidget {
  final OfferTicketModel ticket;

  const OfferTicketPage({super.key, required this.ticket});

  @override
  State<OfferTicketPage> createState() => _OfferTicketPageState();
}

class _OfferTicketPageState extends State<OfferTicketPage> {
  final GlobalKey _ticketKey = GlobalKey();
  bool _isSharing = false;

  Color _getStatusColor() {
    switch (widget.ticket.status.toLowerCase()) {
      case 'valid':
      case 'active':
      case 'in_use':
        return _green;
      case 'used':
      case 'scanned':
        return _brown;
      case 'expired':
        return _ember.last;
      default:
        return _amber;
    }
  }

  String _statusEmoji() {
    switch (widget.ticket.status.toLowerCase()) {
      case 'valid':
      case 'active':
        return '✅';
      case 'in_use':
        return '🎢';
      case 'used':
      case 'scanned':
        return '🏁';
      case 'expired':
        return '⌛';
      default:
        return '⏳';
    }
  }

  Future<void> _shareTicket() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      // Try to capture ticket card as image for sharing
      final boundary =
          _ticketKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;

      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final bytes = byteData.buffer.asUint8List();
          final dir = await getTemporaryDirectory();
          final file = File(
            '${dir.path}/offer-ticket-${widget.ticket.id.substring(0, 8)}.png',
          );
          await file.writeAsBytes(bytes, flush: true);
          await Share.shareXFiles(
            [XFile(file.path, mimeType: 'image/png')],
            text:
                '${'offer_ticket'.tr()} — ${widget.ticket.ticketKind.tr()} — ${widget.ticket.status.tr()}',
          );
          return;
        }
      }

      // Fallback: share text
      final text = [
        'offer_ticket'.tr(),
        '${'type'.tr()}: ${widget.ticket.ticketKind.tr()}',
        '${'status'.tr()}: ${widget.ticket.status.tr()}',
        if (widget.ticket.expiresAt != null)
          '${'expires_at'.tr()}: ${DateFormat('dd MMM yyyy', 'en').format(widget.ticket.expiresAt!)}',
      ].join('\n');
      await Share.share(text);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('error_occurred'.tr())));
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  void _copyId() {
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: widget.ticket.id));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('id_copied'.tr())));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final data = t.qrData ?? '';
    final statusColor = _getStatusColor();
    final lang = context.locale.languageCode;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopBar(sharing: _isSharing, onShare: _shareTicket),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── The pass (captured as an image for sharing) ──
                      RepaintBoundary(
                            key: _ticketKey,
                            child: _Pass(
                              kind: t.ticketKind.tr(),
                              status: t.status.tr(),
                              statusEmoji: _statusEmoji(),
                              statusColor: statusColor,
                              qrData: data,
                            ),
                          )
                          .animate()
                          .fadeIn(duration: 320.ms)
                          .scale(
                            begin: const Offset(0.94, 0.94),
                            end: const Offset(1, 1),
                            curve: Curves.easeOutBack,
                          ),
                      const SizedBox(height: 16),

                      // ── Ticket facts ──
                      _FactsCard(
                        tiles: [
                          _FactTile(
                            emoji: '🎫',
                            label: 'type'.tr(),
                            value: t.ticketKind.tr(),
                          ),
                          _FactTile(
                            emoji: _statusEmoji(),
                            label: 'status'.tr(),
                            value: t.status.tr(),
                            color: statusColor,
                          ),
                          if (t.scannedAt != null)
                            _FactTile(
                              emoji: '📷',
                              label: 'scanned_at'.tr(),
                              value: _stamp(t.scannedAt!, lang),
                            ),
                          if (t.expiresAt != null)
                            _FactTile(
                              emoji: '⏰',
                              label: 'expires_at'.tr(),
                              value: _stamp(t.expiresAt!, lang),
                            ),
                        ],
                        id: t.id,
                        onCopyId: _copyId,
                      ),
                      const SizedBox(height: 18),

                      // ── Share button ──
                      _ShareButton(busy: _isSharing, onTap: _shareTicket),
                    ],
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

// ─────────────────────────────── Top bar ───────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({required this.sharing, required this.onShare});

  final bool sharing;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    BoxDecoration box() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _peach, width: 1.5),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: box(),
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
              'offer_ticket'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          Tooltip(
            message: 'share'.tr(),
            child: GestureDetector(
              onTap: sharing ? null : onShare,
              child: Container(
                width: 44,
                height: 44,
                decoration: box(),
                alignment: Alignment.center,
                child: sharing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _ember.last,
                        ),
                      )
                    : const Icon(Iconsax.share, color: _ink, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Pass ───────────────────────────────

class _Pass extends StatelessWidget {
  const _Pass({
    required this.kind,
    required this.status,
    required this.statusEmoji,
    required this.statusColor,
    required this.qrData,
  });

  final String kind;
  final String status;
  final String statusEmoji;
  final Color statusColor;
  final String qrData;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header: logo, kind and status ──
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: _ember),
            ),
            child: Row(
              children: [
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Image.asset(
                    'assets/imgs/kinetic.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    kind,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$statusEmoji $status',
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Spotlight stage ──
          SizedBox(
            height: 330,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: const SizedBox.expand()
                      .animate(onPlay: (c) => c.repeat())
                      .custom(
                        duration: 24.seconds,
                        builder: (_, v, __) =>
                            CustomPaint(painter: _SpotlightPainter(turn: v)),
                      ),
                ),
                if (qrData.isNotEmpty)
                  _QrStage(data: qrData)
                else
                  const _EmptyStage(),
                for (final s in const [
                  (x: -0.78, y: -0.78, d: 0),
                  (x: 0.82, y: -0.62, d: 500),
                  (x: 0.74, y: 0.8, d: 1000),
                ])
                  Align(
                    alignment: Alignment(s.x, s.y),
                    child: const Text('✨', style: TextStyle(fontSize: 18))
                        .animate(
                          delay: s.d.ms,
                          onPlay: (c) => c.repeat(reverse: true),
                        )
                        .fadeIn(duration: 900.ms)
                        .scale(
                          begin: const Offset(0.6, 0.6),
                          end: const Offset(1.1, 1.1),
                          duration: 900.ms,
                        ),
                  ),
              ],
            ),
          ),

          // ── Gate hints ──
          if (qrData.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _sun.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '☀️ ${'pass_brightness_hint'.tr()}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF8A5A00),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('🔒', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'do_not_share_qr_warning'.tr(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _brown,
                            height: 1.4,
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

/// Soft sun rays fanning out from the centre of the stage.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({required this.turn});

  /// 0..1 — one full slow rotation.
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.longestSide;

    // Warm glow under the rays.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [_sun.withValues(alpha: 0.35), _cream, Colors.white],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r / 1.6)),
    );

    const rays = 16;
    const sweep = math.pi / rays;
    final base = turn * 2 * math.pi;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          _ember.first.withValues(alpha: 0.28),
          _sun.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: r * 0.75));

    for (var i = 0; i < rays; i++) {
      final a = base + i * 2 * sweep;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a), c.dy + r * math.sin(a))
        ..lineTo(c.dx + r * math.cos(a + sweep), c.dy + r * math.sin(a + sweep))
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter old) => old.turn != turn;
}

/// Pure white stage with viewfinder brackets around the QR.
class _QrStage extends StatelessWidget {
  const _QrStage({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 270,
      height: 270,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: QrImageView(
                data: data,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: _ink,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: _ink,
                ),
              ),
            ),
          ),
          const Positioned.fill(child: CustomPaint(painter: _BracketPainter())),
        ],
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  const _BracketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: _ember,
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const len = 34.0;
    const inset = 2.5;
    final w = size.width - inset;
    final h = size.height - inset;
    for (final corner in [
      [
        const Offset(inset, inset + len),
        const Offset(inset, inset),
        const Offset(inset + len, inset),
      ],
      [Offset(w - len, inset), Offset(w, inset), Offset(w, inset + len)],
      [Offset(inset, h - len), Offset(inset, h), Offset(inset + len, h)],
      [Offset(w - len, h), Offset(w, h), Offset(w, h - len)],
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(corner[0].dx, corner[0].dy)
          ..lineTo(corner[1].dx, corner[1].dy)
          ..lineTo(corner[2].dx, corner[2].dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🕐', style: TextStyle(fontSize: 46))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1000.ms),
          const SizedBox(height: 12),
          Text(
            'qr_not_ready'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _brown,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Facts ───────────────────────────────

class _FactsCard extends StatelessWidget {
  const _FactsCard({
    required this.tiles,
    required this.id,
    required this.onCopyId,
  });

  final List<_FactTile> tiles;
  final String id;
  final VoidCallback onCopyId;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = (c.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final tile in tiles) SizedBox(width: w, child: tile),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Iconsax.hashtag, size: 16, color: _brown),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    id,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: _brown,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: onCopyId,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: _peach, width: 1.5),
                    ),
                    child: Icon(Iconsax.copy, size: 16, color: _ember.last),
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

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.emoji,
    required this.label,
    required this.value,
    this.color,
  });

  final String emoji;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _peach.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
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
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color ?? _ink,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap();
            },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: busy ? 0.7 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: _ember),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _ember.last.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                const Icon(Iconsax.share, size: 20, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                busy ? 'loading'.tr() : 'share'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
