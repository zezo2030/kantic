import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../domain/repositories/gift_orders_repository.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

TextStyle _font(double size, FontWeight weight, Color color, {double? h}) =>
    TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: h,
    );

class GiftShareReadyPage extends StatefulWidget {
  const GiftShareReadyPage({
    super.key,
    required this.giftOrderId,
    required this.claimUrl,
    required this.recipientPhone,
    required this.title,
    this.branchName,
  });

  final String giftOrderId;
  final String? claimUrl;
  final String? recipientPhone;
  final String title;
  final String? branchName;

  @override
  State<GiftShareReadyPage> createState() => _GiftShareReadyPageState();
}

class _GiftShareReadyPageState extends State<GiftShareReadyPage> {
  late final GiftOrdersRepository _repository;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _repository = GetIt.instance<GiftOrdersRepository>();
  }

  Future<void> _shareViaWhatsApp() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await _repository.resendInvite(widget.giftOrderId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('gift_invite_rescheduled'.tr())));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          child: Column(
            children: [
              const _TopBar(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(
                    children: [
                      _Envelope(
                        phone: widget.recipientPhone,
                        title: widget.title,
                        branch: widget.branchName,
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'gift_delivery_sent_title'.tr(),
                        textAlign: TextAlign.center,
                        style: _font(22, FontWeight.w900, _ink),
                      ).animate(delay: 500.ms).fadeIn(duration: 300.ms),
                      const SizedBox(height: 10),
                      Text(
                        'gift_delivery_sent_subtitle'.tr(args: [widget.title]),
                        textAlign: TextAlign.center,
                        style: _font(14, FontWeight.w600, _brown, h: 1.7),
                      ).animate(delay: 600.ms).fadeIn(duration: 300.ms),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PostalButton(
                      filled: true,
                      label: 'gift_resend_invite'.tr(),
                      icon: Iconsax.refresh,
                      busy: _sharing,
                      onTap: _sharing ? null : _shareViaWhatsApp,
                    ),
                    const SizedBox(height: 12),
                    _PostalButton(
                      filled: false,
                      label: 'go_to_my_gifts'.tr(),
                      icon: Iconsax.gift,
                      onTap: () {
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          AppRoutes.myGifts,
                          (route) => route.isFirst,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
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
              'gift_delivery_sent_title'.tr(),
              style: _font(24, FontWeight.w900, _ink),
            ),
          ),
          const Text('📮', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: -4, duration: 800.ms),
        ],
      ),
    );
  }
}

/// A sealed airmail envelope: striped border, flap closed with a wax seal,
/// a postage stamp, a postmark with today's date and the recipient written
/// on the address lines.
class _Envelope extends StatelessWidget {
  const _Envelope({required this.phone, required this.title, this.branch});

  final String? phone;
  final String title;
  final String? branch;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final lang = context.locale.languageCode;
    final postmark = '${now.day} ${DateFormat('MMM', lang).format(now)}';

    return AspectRatio(
          aspectRatio: 1.2,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBF4),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: _ember.first.withValues(alpha: 0.16),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: LayoutBuilder(
                builder: (context, box) {
                  final flapDepth = box.maxHeight * 0.34;
                  return Stack(
                    children: [
                      const Positioned.fill(
                        child: CustomPaint(painter: _AirmailPainter()),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _FlapPainter(depth: flapDepth),
                        ),
                      ),
                      // Wax seal at the tip of the flap.
                      Positioned(
                        top: flapDepth - 26,
                        left: 0,
                        right: 0,
                        child: Center(
                          child:
                              Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      gradient: const RadialGradient(
                                        colors: [
                                          Color(0xFFFF5A1F),
                                          Color(0xFFC40000),
                                        ],
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: _ember.last.withValues(
                                            alpha: 0.35,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      '🎁',
                                      style: TextStyle(fontSize: 22),
                                    ),
                                  )
                                  .animate(delay: 350.ms)
                                  .scale(
                                    begin: const Offset(1.8, 1.8),
                                    end: const Offset(1, 1),
                                    duration: 380.ms,
                                    curve: Curves.easeOutBack,
                                  )
                                  .fadeIn(duration: 150.ms),
                        ),
                      ),
                      // Stamp and postmark in the top corner.
                      const PositionedDirectional(
                        top: 20,
                        end: 20,
                        child: _Stamp(),
                      ),
                      PositionedDirectional(
                        top: 62,
                        end: 16,
                        child: _Postmark(text: postmark),
                      ),
                      // Address block.
                      PositionedDirectional(
                        start: 26,
                        end: 26,
                        bottom: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'gift_recipient_title'.tr(),
                              style: _font(11, FontWeight.w800, _brown),
                            ),
                            if (phone != null && phone!.trim().isNotEmpty)
                              _AddressLine(
                                child: Text(
                                  phone!.trim(),
                                  textDirection: TextDirection.ltr,
                                  style: _font(18, FontWeight.w900, _ink),
                                ),
                              ),
                            _AddressLine(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _font(14, FontWeight.w800, _ink),
                              ),
                            ),
                            if (branch != null && branch!.trim().isNotEmpty)
                              _AddressLine(
                                child: Text(
                                  '📍 ${branch!.trim()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _font(12, FontWeight.w700, _brown),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        )
        .animate()
        .moveY(begin: 60, end: 0, duration: 550.ms, curve: Curves.easeOutBack)
        .fadeIn(duration: 300.ms)
        .then()
        .shake(hz: 2, rotation: 0.015, duration: 500.ms);
  }
}

class _AddressLine extends StatelessWidget {
  const _AddressLine({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 6, bottom: 3),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _peach, width: 1.5)),
      ),
      child: child,
    );
  }
}

/// Postage stamp with a perforated edge.
class _Stamp extends StatelessWidget {
  const _Stamp();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
          angle: 0.06,
          child: ClipPath(
            clipper: const _PerforationClipper(bite: 3, step: 9),
            child: Container(
              width: 56,
              height: 66,
              color: Colors.white,
              padding: const EdgeInsets.all(6),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_sun, Color(0xFFFF8A00)],
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
                alignment: Alignment.center,
                child: const Text('🎀', style: TextStyle(fontSize: 26)),
              ),
            ),
          ),
        )
        .animate(delay: 550.ms)
        .scale(
          begin: const Offset(1.5, 1.5),
          end: const Offset(1, 1),
          duration: 320.ms,
          curve: Curves.easeOutBack,
        )
        .fadeIn(duration: 150.ms);
  }
}

/// Round postmark with today's date and wavy cancel lines.
class _Postmark extends StatelessWidget {
  const _Postmark({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = _brown.withValues(alpha: 0.55);
    // The circle sits beside the stamp; the cancel waves run across it.
    return Transform.rotate(
      angle: -0.2,
      child: SizedBox(
        width: 100,
        height: 50,
        child: Stack(
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ink, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: _font(10, FontWeight.w900, ink, h: 1.1),
                ),
              ),
            ),
            PositionedDirectional(
              end: 0,
              top: 17,
              width: 50,
              height: 16,
              child: CustomPaint(painter: _WavesPainter(color: ink)),
            ),
          ],
        ),
      ),
    ).animate(delay: 800.ms).fadeIn(duration: 300.ms);
  }
}

/// Stamp-shaped button: perforated top and bottom edges.
class _PostalButton extends StatelessWidget {
  const _PostalButton({
    required this.filled,
    required this.label,
    required this.icon,
    required this.onTap,
    this.busy = false,
  });

  final bool filled;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    const clipper = _PerforationClipper(bite: 4, step: 14, sides: false);
    final face = Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: filled ? const LinearGradient(colors: _ember) : null,
        color: filled ? null : Colors.white,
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
          Text(
            label,
            style: _font(16, FontWeight.w900, filled ? Colors.white : _ink),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: onTap,
      child: filled
          ? ClipPath(clipper: clipper, child: face)
          // A peach stamp behind the white one draws the perforated border.
          : ClipPath(
              clipper: clipper,
              child: Container(
                color: _peach,
                padding: const EdgeInsets.all(1.5),
                child: ClipPath(clipper: clipper, child: face),
              ),
            ),
    );
  }
}

/// Rectangle with half-circle bites along its edges, like stamp perforation.
class _PerforationClipper extends CustomClipper<Path> {
  const _PerforationClipper({
    required this.bite,
    required this.step,
    this.sides = true,
  });

  final double bite;
  final double step;
  final bool sides;

  @override
  Path getClip(Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      );
    final holes = Path();
    for (double x = step / 2; x < size.width; x += step) {
      holes.addOval(Rect.fromCircle(center: Offset(x, 0), radius: bite));
      holes.addOval(
        Rect.fromCircle(center: Offset(x, size.height), radius: bite),
      );
    }
    if (sides) {
      for (double y = step / 2; y < size.height; y += step) {
        holes.addOval(Rect.fromCircle(center: Offset(0, y), radius: bite));
        holes.addOval(
          Rect.fromCircle(center: Offset(size.width, y), radius: bite),
        );
      }
    }
    return Path.combine(PathOperation.difference, body, holes);
  }

  @override
  bool shouldReclip(covariant _PerforationClipper oldClipper) =>
      oldClipper.bite != bite ||
      oldClipper.step != step ||
      oldClipper.sides != sides;
}

/// Red and orange airmail stripes running round the envelope's edge.
class _AirmailPainter extends CustomPainter {
  const _AirmailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const band = 9.0;
    final rect = Offset.zero & size;
    final frame = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      Path()..addRect(rect.deflate(band)),
    );
    canvas.save();
    canvas.clipPath(frame);
    final colors = [_ember.last, Colors.white, _ember.first, Colors.white];
    var i = 0;
    for (double x = -size.height; x < size.width + size.height; x += 12) {
      final stripe = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 12, 0)
        ..lineTo(x + 12 - size.height, size.height)
        ..lineTo(x - size.height, size.height)
        ..close();
      canvas.drawPath(stripe, Paint()..color = colors[i++ % colors.length]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The closed flap: a shaded triangle from both top corners to the seal.
class _FlapPainter extends CustomPainter {
  const _FlapPainter({required this.depth});

  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 9.0;
    final tip = Offset(size.width / 2, depth);
    final flap = Path()
      ..moveTo(inset, inset)
      ..lineTo(size.width - inset, inset)
      ..lineTo(tip.dx, tip.dy)
      ..close();
    canvas.drawPath(flap, Paint()..color = const Color(0xFFFFF0DE));
    canvas.drawPath(
      flap,
      Paint()
        ..color = _peach
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FlapPainter oldDelegate) =>
      oldDelegate.depth != depth;
}

class _WavesPainter extends CustomPainter {
  const _WavesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (var row = 0; row < 3; row++) {
      final y = 3 + row * 5.0;
      final path = Path()..moveTo(0, y);
      for (double x = 0; x < size.width; x += 8) {
        path.quadraticBezierTo(x + 2, y - 2.5, x + 4, y);
        path.quadraticBezierTo(x + 6, y + 2.5, x + 8, y);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavesPainter oldDelegate) =>
      oldDelegate.color != color;
}
