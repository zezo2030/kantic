import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'auth_form_parts.dart';

/// A park entry wristband tilted across the screen, bleeding off both edges.
/// What the visitor types is printed on it through [child]; its snap closes
/// with a check when [snapped] turns true.
class PlayWristband extends StatefulWidget {
  final Widget child;
  final bool snapped;
  final double height;

  /// Leaves out the logo and the snap, giving [child] the whole strap.
  final bool bare;

  const PlayWristband({
    super.key,
    required this.child,
    required this.snapped,
    required this.height,
    this.bare = false,
  });

  @override
  State<PlayWristband> createState() => _PlayWristbandState();
}

class _PlayWristbandState extends State<PlayWristband>
    with SingleTickerProviderStateMixin {
  static const _bandHeight = 104.0;

  /// How far the band runs past each screen edge, so the tilt never shows
  /// its ends.
  static const _bleed = 70.0;

  late final AnimationController _swing = AnimationController(
    duration: const Duration(milliseconds: 3200),
    vsync: this,
  )..repeat();

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    return SizedBox(
      height: widget.height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          for (final (align, emoji, delay) in const [
            (Alignment(-0.84, -0.86), '⭐', 0),
            (Alignment(0.78, -0.92), '🎈', 450),
            (Alignment(0.84, 0.92), '✨', 900),
          ])
            Align(
              alignment: align,
              child: Text(emoji, style: const TextStyle(fontSize: 20))
                  .animate(
                    delay: delay.ms,
                    onPlay: (c) => c.repeat(reverse: true),
                  )
                  .moveY(begin: -4, end: 4, duration: 1500.ms),
            ),
          AnimatedBuilder(
            animation: _swing,
            builder: (context, child) => Transform.rotate(
              angle: -0.075 + sin(_swing.value * 2 * pi) * 0.012,
              child: child,
            ),
            child: OverflowBox(
              minWidth: width + _bleed * 2,
              maxWidth: width + _bleed * 2,
              child: _Band(
                height: _bandHeight,
                inset: _bleed + 14,
                snapped: widget.snapped,
                bare: widget.bare,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Band extends StatelessWidget {
  final double height;
  final double inset;
  final bool snapped;
  final bool bare;
  final Widget child;

  const _Band({
    required this.height,
    required this.inset,
    required this.snapped,
    required this.bare,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: kAuthEmber),
        boxShadow: [
          BoxShadow(
            color: kAuthEmber.last.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _StitchPainter(),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: inset, end: inset),
          child: bare
              ? child
              : Row(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: kAuthPeach, width: 3),
                      ),
                      child: Image.asset(
                        'assets/imgs/kinetic.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: child),
                    const SizedBox(width: 8),
                    _Snap(closed: snapped),
                  ],
                ),
        ),
      ),
    );
  }
}

/// The strap's punched hole; the check snaps into it.
class _Snap extends StatelessWidget {
  final bool closed;

  const _Snap({required this.closed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: kAuthEmber.last.withValues(alpha: 0.55),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
                width: 2,
              ),
            ),
          ),
          AnimatedScale(
            scale: closed ? 1 : 0,
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            child: Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_rounded,
                size: 20,
                color: kAuthEmber.last,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StitchPainter extends CustomPainter {
  const _StitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final y in [7.0, size.height - 7]) {
      for (var x = 0.0; x < size.width; x += 15) {
        canvas.drawLine(Offset(x, y), Offset(x + 7, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StitchPainter oldDelegate) => false;
}
