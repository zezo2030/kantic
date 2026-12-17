import 'package:flutter/material.dart';

/// The centre of the avatar circle in the intro video.
const _origin = Alignment(-0.02, -0.08);
const _ringColors = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _ringWidth = 10.0;

/// Opens the new page through a circle growing out of the intro video's
/// avatar, led by a ring in the same colours as the avatar's.
class CircularRevealRoute extends PageRouteBuilder<dynamic> {
  CircularRevealRoute({required super.settings, required Widget page})
    : super(
        transitionDuration: const Duration(milliseconds: 1000),
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final progress = CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
          );
          return CustomPaint(
            foregroundPainter: _RingPainter(progress),
            child: ClipPath(
              clipper: _CircleClipper(progress),
              child: ScaleTransition(
                scale: Tween<double>(begin: 1.12, end: 1).animate(progress),
                child: child,
              ),
            ),
          );
        },
      );
}

Rect _circle(Size size, double progress) {
  final center = _origin.alongSize(size);
  final farthestCorner = Offset(
    center.dx > size.width / 2 ? center.dx : size.width - center.dx,
    center.dy > size.height / 2 ? center.dy : size.height - center.dy,
  );
  return Rect.fromCircle(
    center: center,
    // Pushes the ring fully off screen by the end.
    radius: progress * (farthestCorner.distance + _ringWidth),
  );
}

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper(this.progress) : super(reclip: progress);

  final Animation<double> progress;

  @override
  Path getClip(Size size) => Path()..addOval(_circle(size, progress.value));

  @override
  bool shouldReclip(_CircleClipper oldClipper) =>
      oldClipper.progress != progress;
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value == 0 || progress.value == 1) return;
    final circle = _circle(size, progress.value);
    canvas.drawOval(
      circle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ringWidth
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: _ringColors,
        ).createShader(circle),
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
