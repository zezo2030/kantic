import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';

/// Brand colours of the original «فعالياتنا» artwork: pink → red → orange.
const _pink = Color(0xFFE0338A);
const _red = Color(0xFFE10000);
const _orange = Color(0xFFFF7A00);

/// «فعالياتنا» banner shaped as a big party ticket: notched sides, a tear-off
/// stub with the count sticker,
/// confetti, a bouncing 🎉 and a gentle swing.
class PlayfulEventsBanner extends StatefulWidget {
  const PlayfulEventsBanner({super.key, required this.count});

  final int count;

  @override
  State<PlayfulEventsBanner> createState() => _PlayfulEventsBannerState();
}

class _PlayfulEventsBannerState extends State<PlayfulEventsBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  static const _stubWidth = 92.0;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child:
          LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  // The stub sits on the trailing side in either direction.
                  final tearX = rtl ? _stubWidth : w - _stubWidth;
                  return SizedBox(
                    height: 124,
                    child: PhysicalShape(
                      clipper: _TicketClipper(tearX),
                      clipBehavior: Clip.antiAlias,
                      color: _red,
                      elevation: 8,
                      shadowColor: _pink.withValues(alpha: 0.6),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: AlignmentDirectional.centerStart,
                                end: AlignmentDirectional.centerEnd,
                                colors: [_pink, _red, _orange],
                              ),
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _t,
                            builder: (context, _) => CustomPaint(
                              painter: _PartyPainter(_t.value, tearX),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(child: _ticketBody()),
                              SizedBox(
                                width: _stubWidth,
                                child: Center(child: _countSticker()),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(
                begin: -0.006,
                end: 0.006,
                duration: 2200.ms,
                curve: Curves.easeInOut,
              ),
    );
  }

  Widget _ticketBody() {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 26, end: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'events_banner_title'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    height: 1.15,
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(
                        color: Color(0x55000000),
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Text('🎉', style: TextStyle(fontSize: 26))
                  .animate(onPlay: (c) => c.repeat())
                  .moveY(begin: 0, end: -8, duration: 380.ms)
                  .then()
                  .moveY(begin: 0, end: 8, duration: 380.ms)
                  .then(delay: 900.ms),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'events_banner_tagline'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _countSticker() {
    return Transform.rotate(
          angle: 0.12,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFFFC23D),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x40000000), offset: Offset(0, 4)),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${widget.count}',
                  style: const TextStyle(
                    color: Color(0xFF3A1A00),
                    fontSize: 22,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'events_banner_count'.tr(args: ['']).trim(),
                  style: const TextStyle(
                    color: Color(0xFF3A1A00),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(
          begin: 0.92,
          end: 1.06,
          duration: 900.ms,
          curve: Curves.easeInOut,
        );
  }
}

/// Rounded ticket with semicircle notches where the stub tears off.
class _TicketClipper extends CustomClipper<Path> {
  _TicketClipper(this.tearX);

  final double tearX;

  @override
  Path getClip(Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
      );
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(tearX, 0), radius: 12))
      ..addOval(
        Rect.fromCircle(center: Offset(tearX, size.height), radius: 12),
      );
    return Path.combine(PathOperation.difference, body, notches);
  }

  @override
  bool shouldReclip(_TicketClipper old) => old.tearX != tearX;
}

class _PartyPainter extends CustomPainter {
  _PartyPainter(this.t, this.tearX);

  final double t;
  final double tearX;

  static const _colors = [
    Color(0xFFFFE066),
    Colors.white,
    Color(0xFF7CF5D9),
    Color(0xFFFFB3E1),
  ];
  static final _pieces = List.generate(16, (i) {
    final r = math.Random(i * 11 + 3);
    return (x: r.nextDouble(), phase: r.nextDouble(), size: 2.0 + r.nextDouble() * 3);
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Tear-off perforation.
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var y = 18.0; y < size.height - 16; y += 10) {
      canvas.drawLine(Offset(tearX, y), Offset(tearX, y + 4), dash);
    }

    // Confetti falling in a loop.
    for (var i = 0; i < _pieces.length; i++) {
      final p = _pieces[i];
      final progress = (t + p.phase) % 1.0;
      final c = Offset(
        size.width * p.x + math.sin(progress * 4 * math.pi) * 6,
        -6 + (size.height + 12) * progress,
      );
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: 0.75);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(progress * 6 * math.pi);
      if (i.isEven) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size * 2, height: p.size),
          paint,
        );
      } else {
        canvas.drawCircle(Offset.zero, p.size / 1.4, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PartyPainter old) => old.t != t || old.tearX != tearX;
}
