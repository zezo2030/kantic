import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import '../theme/app_colors.dart';

/// Base for the Branches / Map switch; follows the given [TabController].
abstract class _TabToggle extends StatefulWidget {
  const _TabToggle({super.key, required this.labels, required this.controller});

  final List<String> labels;
  final TabController controller;
}

abstract class _TabToggleState<T extends _TabToggle> extends State<T> {
  int get index => widget.controller.index;

  static const icons = [Iconsax.shop, Iconsax.map_1];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTab);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (!mounted) return;
    onIndexChanged();
    setState(() {});
  }

  void onIndexChanged() {}

  void select(int i) {
    if (i == index) return;
    HapticFeedback.selectionClick();
    widget.controller.animateTo(
      i,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }
}

/// Branches / Map switch: one big circular button showing where you'll go
/// next, wrapped in a spinning gradient ring. Tapping flips the orb in 3D to
/// the other view.
class OrbTabToggle extends _TabToggle {
  const OrbTabToggle({
    super.key,
    required super.labels,
    required super.controller,
  });

  @override
  State<OrbTabToggle> createState() => _OrbTabToggleState();
}

class _OrbTabToggleState extends _TabToggleState<OrbTabToggle>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  bool _pressed = false;

  @override
  void dispose() {
    _spin.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final next = index == 0 ? 1 : 0;
    const size = 76.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () => select(next),
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size + 16,
              height: size + 16,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Breathing glow halo.
                  AnimatedBuilder(
                    animation: _breath,
                    builder: (_, _) => Container(
                      width: size + 16 * _breath.value,
                      height: size + 16 * _breath.value,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primaryRed.withValues(
                          alpha: 0.25 * (1 - _breath.value),
                        ),
                      ),
                    ),
                  ),
                  // Spinning conic ring.
                  RotationTransition(
                    turns: _spin,
                    child: Container(
                      width: size + 6,
                      height: size + 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            Color(0xFFFFC23D),
                            Color(0xFFFF5E00),
                            Color(0xFFE10000),
                            Color(0xFFFF5E00),
                            Color(0xFFFFC23D),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: size,
                    height: size,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF1C1512),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 550),
                      transitionBuilder: (child, anim) => AnimatedBuilder(
                        animation: anim,
                        child: child,
                        builder: (context, child) => Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.002)
                            ..rotateY((1 - anim.value) * math.pi / 2),
                          child: Opacity(opacity: anim.value, child: child),
                        ),
                      ),
                      child: Icon(
                        _TabToggleState.icons[next],
                        key: ValueKey(next),
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1512),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (child, anim) => SlideTransition(
                  position: Tween(begin: const Offset(0, 0.6), end: Offset.zero)
                      .animate(
                        CurvedAnimation(
                          parent: anim,
                          curve: Curves.easeOutBack,
                        ),
                      ),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Text(
                  widget.labels[next],
                  key: ValueKey(next),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
