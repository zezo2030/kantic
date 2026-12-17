import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Page background shared by the Playful screens.
const kPlayfulCream = Color(0xFFFFF6EC);

/// Orange sky with two rolling cream waves at the bottom edge.
class PlayfulWavePainter extends CustomPainter {
  PlayfulWavePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF8A00), Color(0xFFFF5E00), Color(0xFFE10000)],
        ).createShader(rect),
    );

    void wave(
      double baseY,
      double amp,
      double speed,
      double phase,
      Color color,
    ) {
      final path = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 4) {
        final y =
            baseY +
            amp *
                math.sin(
                  (x / size.width * 2 * math.pi) +
                      t * 2 * math.pi * speed +
                      phase,
                );
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    wave(size.height - 58, 10, 1, 0, Colors.white.withValues(alpha: 0.25));
    wave(size.height - 40, 12, -1, 1.5, kPlayfulCream);
  }

  @override
  bool shouldRepaint(PlayfulWavePainter old) => old.t != t;
}

/// Confetti dots, stars and squiggles drifting across the header.
class PlayfulConfettiPainter extends CustomPainter {
  PlayfulConfettiPainter(this.t);

  final double t;

  static const _colors = [
    Color(0xFFFFE08A),
    Colors.white,
    Color(0xFFFFB3C7),
    Color(0xFFB3F5E1),
  ];
  static final _pieces = List.generate(16, (i) {
    final r = math.Random(i * 97 + 3);
    return (
      x: r.nextDouble(),
      y: r.nextDouble() * 0.7,
      size: 3 + r.nextDouble() * 5,
      phase: r.nextDouble() * 2 * math.pi,
      kind: i % 3,
      color: _colors[i % _colors.length],
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * 2 * math.pi;
    for (final p in _pieces) {
      final c = Offset(
        size.width * p.x + math.sin(a + p.phase) * 10,
        size.height * p.y + math.cos(a * 2 + p.phase) * 8,
      );
      final paint = Paint()..color = p.color.withValues(alpha: 0.75);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a + p.phase);
      switch (p.kind) {
        case 0:
          canvas.drawCircle(Offset.zero, p.size / 2, paint);
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 1.8,
                height: p.size * 0.8,
              ),
              const Radius.circular(2),
            ),
            paint,
          );
        default:
          final star = Path();
          for (var k = 0; k < 10; k++) {
            final rr = k.isEven ? p.size : p.size * 0.45;
            final ang = k * math.pi / 5;
            final pt = Offset(rr * math.cos(ang), rr * math.sin(ang));
            k == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(star..close(), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PlayfulConfettiPainter old) => old.t != t;
}
