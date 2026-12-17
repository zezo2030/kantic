import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One destination in the bottom navigation bar.
class NavItemSpec {
  const NavItemSpec({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];

/// Animates a fractional "selected position" between items
/// so the bar can draw its indicator anywhere along it.
abstract class _SlidingNav extends StatefulWidget {
  const _SlidingNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onTap,
  });

  final List<NavItemSpec> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;
}

abstract class _SlidingNavState<T extends _SlidingNav> extends State<T>
    with SingleTickerProviderStateMixin {
  Duration get duration => const Duration(milliseconds: 650);
  Curve get curve => Curves.easeOutCubic;

  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: duration,
    value: 1,
  );
  late double _from = widget.selectedIndex.toDouble();
  late double _to = _from;

  /// Raw 0→1 progress of the current move.
  double get t => controller.value;

  /// Current indicator position in item units (may overshoot with elastic curves).
  double get position => lerpDouble(_from, _to, curve.transform(t))!;

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _from = position;
      _to = widget.selectedIndex.toDouble();
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  /// Horizontal center of [index] inside a bar of [width] with side [padding].
  double centerX(double index, double width, double padding) {
    final slot = (width - 2 * padding) / widget.items.length;
    final x = padding + (index + 0.5) * slot;
    return Directionality.of(context) == TextDirection.rtl ? width - x : x;
  }

  void select(int i) {
    if (i != widget.selectedIndex) HapticFeedback.selectionClick();
    widget.onTap(i);
  }
}

/// Animates 0→1 when [active] turns on and back when it turns off.
class _ActiveTween extends StatelessWidget {
  const _ActiveTween({required this.active, required this.builder});

  final bool active;
  final Widget Function(BuildContext context, double v) builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: active ? 1 : 0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

// ───────────────────────────── Notch ─────────────────────────────

/// White bar with a smooth cradle carved out of its top edge. A gradient orb
/// rests in the cradle and hops to the next tab while the cradle follows it.
class NotchNavBar extends _SlidingNav {
  const NotchNavBar({
    super.key,
    required super.items,
    required super.selectedIndex,
    required super.onTap,
  });

  @override
  State<NotchNavBar> createState() => _NotchNavBarState();
}

class _NotchNavBarState extends _SlidingNavState<NotchNavBar> {
  static const _barHeight = 60.0;
  static const _rise = 24.0;
  static const _orb = 50.0;
  static const _padding = 18.0;

  @override
  Duration get duration => const Duration(milliseconds: 700);

  @override
  Curve get curve => Curves.easeInOutBack;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return SizedBox(
      height: _barHeight + _rise,
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final x = centerX(position, constraints.maxWidth, _padding);
            final hop = math.sin(math.pi * t) * 12;
            final selected = widget.items[widget.selectedIndex];
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: _rise,
                  left: 0,
                  right: 0,
                  height: _barHeight,
                  child: CustomPaint(painter: _NotchPainter(x, surface)),
                ),
                Positioned(
                  top: _rise,
                  left: 0,
                  right: 0,
                  height: _barHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _padding),
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.items.length; i++)
                          Expanded(child: _notchItem(i)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: x - _orb / 2,
                  top: _rise + 4 - _orb / 2 - hop,
                  child: GestureDetector(
                    onTap: () => select(widget.selectedIndex),
                    child: Transform.rotate(
                      angle: math.sin(math.pi * t) * 0.25,
                      child: Container(
                        width: _orb,
                        height: _orb,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _ember,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _ember.last.withValues(alpha: 0.45),
                              blurRadius: 18 + hop,
                              offset: Offset(0, 8 + hop / 2),
                            ),
                          ],
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 420),
                          switchInCurve: Curves.easeOutBack,
                          transitionBuilder: (child, anim) =>
                              RotationTransition(
                                turns: Tween(
                                  begin: -0.25,
                                  end: 0.0,
                                ).animate(anim),
                                child: ScaleTransition(
                                  scale: anim,
                                  child: child,
                                ),
                              ),
                          child: Icon(
                            selected.activeIcon,
                            key: ValueKey(widget.selectedIndex),
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _notchItem(int i) {
    final item = widget.items[i];
    final active = i == widget.selectedIndex;
    final primary = _ember.last;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => select(i),
      child: _ActiveTween(
        active: active,
        builder: (context, v) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // The orb shows the active icon, so the slot's own icon sinks away.
            Opacity(
              opacity: 1 - v,
              child: Transform.translate(
                offset: Offset(0, 14 * v),
                child: Icon(item.icon, color: Colors.grey.shade500, size: 23),
              ),
            ),
            SizedBox(height: 4 + 8 * v),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color.lerp(Colors.grey.shade500, primary, v),
                fontSize: 11,
                fontWeight: v > 0.5 ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotchPainter extends CustomPainter {
  _NotchPainter(this.x, this.color);

  final double x;
  final Color color;

  static const _radius = 22.0;
  static const _halfWidth = 46.0;
  static const _depth = 32.0;

  @override
  void paint(Canvas canvas, Size size) {
    const r = _radius;
    final w = size.width, h = size.height;
    final left = math.max(x - _halfWidth, r);
    final right = math.min(x + _halfWidth, w - r);
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(left, 0)
      ..cubicTo(x - 32, 0, x - 34, _depth, x, _depth)
      ..cubicTo(x + 34, _depth, x + 32, 0, right, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..close();
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.5), 14, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.x != x || old.color != color;
}
