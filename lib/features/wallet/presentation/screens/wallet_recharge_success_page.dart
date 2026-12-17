import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

class WalletRechargeSuccessPage extends StatelessWidget {
  final String paymentId;

  const WalletRechargeSuccessPage({super.key, required this.paymentId});

  void _home(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.main, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final shortId = paymentId.length > 8
        ? '${paymentId.substring(0, 8)}...'
        : paymentId;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _CoinRain(),
                  const SizedBox(height: 8),
                  Text(
                        'payment_success_title'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                          height: 1.3,
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 900.ms, duration: 350.ms)
                      .slideY(begin: 0.3),
                  const SizedBox(height: 8),
                  Text(
                    'wallet_recharge_success_hint'.tr(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _brown,
                      height: 1.5,
                    ),
                  ).animate().fadeIn(delay: 1050.ms, duration: 350.ms),
                  const SizedBox(height: 18),
                  // Transaction id as a small receipt chip.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _peach, width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🧾', style: TextStyle(fontSize: 15)),
                        const SizedBox(width: 8),
                        Text(
                          'transaction_id'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _brown,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          shortId,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 1200.ms, duration: 300.ms),
                  const SizedBox(height: 34),
                  GestureDetector(
                        onTap: () => _home(context),
                        child: Container(
                          height: 56,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: _ember),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: _ember.last.withValues(alpha: 0.3),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('🏠', style: TextStyle(fontSize: 18)),
                              const SizedBox(width: 8),
                              Text(
                                'back_to_home'.tr(),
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
                      )
                      .animate()
                      .fadeIn(delay: 1350.ms, duration: 300.ms)
                      .slideY(begin: 0.4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold coins fall from above and drop into a green check medal, which
/// bounces in once the first coins land.
class _CoinRain extends StatelessWidget {
  const _CoinRain();

  // (horizontal position -1..1, delay ms, size, spin direction)
  static const _coins = [
    (-0.55, 0, 30.0, 1.0),
    (0.35, 120, 26.0, -1.0),
    (-0.15, 240, 34.0, 1.0),
    (0.6, 360, 24.0, -1.0),
    (0.05, 480, 28.0, 1.0),
    (-0.4, 600, 22.0, -1.0),
    (0.25, 720, 30.0, 1.0),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 300,
      width: 300,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft glow ring behind the medal.
          Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _sun.withValues(alpha: 0.18),
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(0.92, 0.92),
                end: const Offset(1.04, 1.04),
                duration: 1600.ms,
                curve: Curves.easeInOut,
              ),
          // Falling coins: each drops from the top into the medal and fades.
          for (final c in _coins)
            Align(
              alignment: Alignment(c.$1, -1),
              child: Text('🪙', style: TextStyle(fontSize: c.$3))
                  .animate(delay: c.$2.ms, onPlay: (ctrl) => ctrl.repeat())
                  .moveY(
                    begin: -20,
                    end: 170,
                    duration: 1100.ms,
                    curve: Curves.easeIn,
                  )
                  .moveX(begin: 0, end: -c.$1 * 90, duration: 1100.ms)
                  .rotate(begin: 0, end: c.$4 * 0.75, duration: 1100.ms)
                  .fadeOut(begin: 1, delay: 850.ms, duration: 250.ms),
            ),
          // The medal itself with a ribbon tail.
          Positioned(
            bottom: 30,
            child:
                Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF45C27A), _green],
                            ),
                            border: Border.all(color: _sun, width: 7),
                            boxShadow: [
                              BoxShadow(
                                color: _green.withValues(alpha: 0.35),
                                blurRadius: 26,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const SizedBox(
                                width: 120,
                                height: 120,
                                child: CustomPaint(painter: _DashRingPainter()),
                              ),
                              const Icon(
                                Icons.check_rounded,
                                size: 74,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                    .animate()
                    .scale(
                      begin: const Offset(0.3, 0.3),
                      end: const Offset(1, 1),
                      delay: 350.ms,
                      duration: 600.ms,
                      curve: Curves.elasticOut,
                    )
                    .fadeIn(delay: 350.ms, duration: 200.ms),
          ),
          // Two sparkles that twinkle near the medal.
          for (final s in const [
            (Alignment(-0.78, 0.35), 0),
            (Alignment(0.8, 0.15), 500),
          ])
            Align(
              alignment: s.$1,
              child: const Text('✨', style: TextStyle(fontSize: 22))
                  .animate(
                    delay: s.$2.ms,
                    onPlay: (c) => c.repeat(reverse: true),
                  )
                  .scale(
                    begin: const Offset(0.6, 0.6),
                    end: const Offset(1.15, 1.15),
                    duration: 900.ms,
                  ),
            ),
        ],
      ),
    );
  }
}

/// Dashed white ring stamped on the medal face.
class _DashRingPainter extends CustomPainter {
  const _DashRingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const n = 28;
    const sweep = 2 * math.pi / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
