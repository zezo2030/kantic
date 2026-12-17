import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' as easy_localization;
import 'package:flutter_animate/flutter_animate.dart';
import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/saudi_phone_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/auth_form_parts.dart';
import '../widgets/language_switcher.dart';
import '../../../../core/navigation/login_gate.dart';

const _ember = kAuthEmber;
const _cream = kPlayfulCream;
const _peach = kAuthPeach;
const _ink = kAuthInk;
const _brown = kAuthBrown;

class KineticLoginScreen extends StatefulWidget {
  const KineticLoginScreen({super.key});

  @override
  State<KineticLoginScreen> createState() => _KineticLoginScreenState();
}

class _KineticLoginScreenState extends State<KineticLoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String _formatLoginError(String message) {
    final normalizedMessage = message.trim();
    final lowerMessage = normalizedMessage.toLowerCase();

    if (lowerMessage == 'invalid_credentials' ||
        normalizedMessage == 'invalid_credentials') {
      return 'invalid_credentials'.tr();
    }

    if (lowerMessage == 'wrong_password' ||
        lowerMessage == 'phone_not_found' ||
        lowerMessage == 'user_not_found' ||
        lowerMessage == 'account_inactive') {
      return lowerMessage.tr();
    }

    if (normalizedMessage.contains('DioException') ||
        normalizedMessage.contains('Exception:') ||
        normalizedMessage.contains('bad response') ||
        normalizedMessage.contains('status code') ||
        normalizedMessage.contains('401')) {
      return 'wrong_password'.tr();
    }

    if (lowerMessage.contains('invalid credentials')) {
      return 'invalid_credentials'.tr();
    } else if (lowerMessage.contains('wrong password') ||
        lowerMessage.contains('incorrect password') ||
        lowerMessage.contains('unauthorized')) {
      return 'wrong_password'.tr();
    } else if (lowerMessage.contains('phone') &&
        (lowerMessage.contains('not found') ||
            lowerMessage.contains('not registered'))) {
      return 'phone_not_found'.tr();
    } else if (lowerMessage.contains('inactive')) {
      return 'account_inactive'.tr();
    }

    if (lowerMessage.contains('invalid')) {
      return 'invalid_credentials'.tr();
    }

    return 'invalid_credentials'.tr();
  }

  @override
  Widget build(BuildContext context) {
    // The strings below use tr() without a context; this rebuilds them when
    // the language changes.
    context.locale;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (!mounted) return;
            if (state is Authenticated) {
              // Under the OTP screens (login -> OTP login) the screen on top
              // does the navigation; doing it here as well opened main twice.
              if (ModalRoute.of(context)?.isCurrent != true) return;
              LoginGate.goHomeAfterLogin(context);
            } else if (state is AuthError) {
              final errorMessage = _formatLoginError(state.message);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(errorMessage)),
                    ],
                  ),
                  backgroundColor: AppColors.errorColor,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  margin: const EdgeInsets.all(16),
                  duration: const Duration(seconds: 4),
                ),
              );
            }
          },
          builder: (context, state) {
            final bool isLoading = state is AuthLoading;
            final bottom = MediaQuery.paddingOf(context).bottom;

            return Stack(
              children: [
                CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  16,
                                  10,
                                  8,
                                  0,
                                ),
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => Navigator.of(context).pop(),
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: _peach,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.arrow_back_rounded,
                                          color: _ink,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    const LanguageSwitcher(),
                                  ],
                                ),
                              ),
                            ),
                            const _TrampolineHero(),
                            Expanded(
                              child:
                                  Container(
                                        padding: EdgeInsets.fromLTRB(
                                          22,
                                          24,
                                          22,
                                          bottom + 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                top: Radius.circular(36),
                                              ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: _brown.withValues(
                                                alpha: 0.12,
                                              ),
                                              blurRadius: 24,
                                              offset: const Offset(0, -6),
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Text(
                                              'welcome_back'.tr(),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontFamily: 'MontserratArabic',
                                                fontSize: 25,
                                                fontWeight: FontWeight.w900,
                                                color: _ink,
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'login_subtitle'.tr(),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontFamily: 'MontserratArabic',
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: _brown,
                                              ),
                                            ),
                                            const SizedBox(height: 20),
                                            AuthPhoneField(
                                              controller: _phoneController,
                                              focusNode: _phoneFocus,
                                              nextFocus: _passwordFocus,
                                            ),
                                            const SizedBox(height: 12),
                                            AuthTextField(
                                              controller: _passwordController,
                                              focusNode: _passwordFocus,
                                              hint:
                                                  'complete_registration_password_hint'
                                                      .tr(),
                                              icon: Icons.lock_outline,
                                              focusedIcon: Icons.lock,
                                              obscurable: true,
                                              validator: (value) {
                                                if (value == null ||
                                                    value.isEmpty) {
                                                  return 'complete_registration_password_required'
                                                      .tr();
                                                }
                                                if (value.length < 6) {
                                                  return 'complete_registration_password_too_short'
                                                      .tr();
                                                }
                                                return null;
                                              },
                                            ),
                                            Align(
                                              alignment: AlignmentDirectional
                                                  .centerStart,
                                              child: TextButton(
                                                onPressed: () =>
                                                    Navigator.pushNamed(
                                                      context,
                                                      AppRoutes
                                                          .forgotPasswordKinetic,
                                                    ),
                                                child: Text(
                                                  'forgot_password'.tr(),
                                                  style: TextStyle(
                                                    color: _ember.last,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    fontFamily:
                                                        'MontserratArabic',
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            AuthSubmitButton(
                                              label: 'login'.tr(),
                                              isLoading: isLoading,
                                              onTap: () {
                                                if (_formKey.currentState!
                                                    .validate()) {
                                                  context.read<AuthCubit>().login(
                                                    phone:
                                                        SaudiPhoneUtils.toE164(
                                                          _phoneController.text,
                                                        ),
                                                    password:
                                                        _passwordController
                                                            .text,
                                                  );
                                                }
                                              },
                                            ),
                                            const Spacer(),
                                            const SizedBox(height: 10),
                                            _RegisterLink(),
                                          ],
                                        ),
                                      )
                                      .animate()
                                      .fadeIn(duration: 350.ms)
                                      .slideY(
                                        begin: 0.12,
                                        end: 0,
                                        duration: 450.ms,
                                        curve: Curves.easeOutCubic,
                                      ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                if (isLoading) const AuthLoadingOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The Kinetic logo bouncing on a trampoline whose bed dips on each landing.
class _TrampolineHero extends StatefulWidget {
  const _TrampolineHero();

  @override
  State<_TrampolineHero> createState() => _TrampolineHeroState();
}

class _TrampolineHeroState extends State<_TrampolineHero>
    with SingleTickerProviderStateMixin {
  static const _ball = 96.0;
  static const _maxDip = 22.0;

  /// Share of each loop spent in the air; the rest is on the bed.
  static const _air = 0.78;

  late final AnimationController _controller = AnimationController(
    duration: const Duration(milliseconds: 1500),
    vsync: this,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final width = screen.width;
    // Taller screens get a higher jump instead of a gap under the form.
    final height = (screen.height * 0.34).clamp(200.0, 310.0);
    final bedY = height - 44;
    final maxLift = bedY - _ball - 14;

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final s in const [
            (Alignment(-0.78, -0.62), '⭐', 0),
            (Alignment(0.8, -0.8), '✨', 300),
            (Alignment(0.62, -0.1), '🎈', 600),
            (Alignment(-0.6, 0.02), '✨', 900),
          ])
            Align(
              alignment: s.$1,
              child: Text(s.$2, style: const TextStyle(fontSize: 22))
                  .animate(
                    delay: s.$3.ms,
                    onPlay: (c) => c.repeat(reverse: true),
                  )
                  .moveY(begin: -5, end: 5, duration: 1400.ms),
            ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final inAir = t < _air;
              final u = t / _air;
              final lift = inAir ? 4 * u * (1 - u) * maxLift : 0.0;
              final press = inAir ? 0.0 : sin((t - _air) / (1 - _air) * pi);
              final dip = press * _maxDip;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TrampolinePainter(
                        bedY: bedY,
                        dip: dip,
                        lift: lift / maxLift,
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width - _ball) / 2,
                    top: bedY - _ball - lift + dip - 2,
                    child: Transform.scale(
                      scaleX: 1 + press * 0.07,
                      scaleY: 1 - press * 0.1,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: _ball,
                        height: _ball,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _peach, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: _ember.first.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/imgs/kinetic.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TrampolinePainter extends CustomPainter {
  _TrampolinePainter({
    required this.bedY,
    required this.dip,
    required this.lift,
  });

  final double bedY;
  final double dip;

  /// 0 on the bed .. 1 at the top of the jump.
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const half = 124.0;
    final left = cx - half;
    final right = cx + half;
    final rect = Rect.fromLTRB(left, bedY - 10, right, bedY + 30);

    // Legs, set in from the rim and splayed towards the floor.
    final legs = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    for (final (top, foot) in [
      (left + 26, left + 8),
      (right - 26, right - 8),
    ]) {
      canvas.drawLine(Offset(top, bedY + 4), Offset(foot, size.height), legs);
    }

    // Shadow that tightens as the logo goes up.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height - 6),
        width: 96 - 44 * lift,
        height: 11 - 4 * lift,
      ),
      Paint()..color = _brown.withValues(alpha: 0.18 - 0.09 * lift),
    );

    // Bed; the control point sits at twice the dip so the curve reaches it.
    canvas.drawPath(
      Path()
        ..moveTo(left, bedY)
        ..quadraticBezierTo(cx, bedY + dip * 2, right, bedY),
      Paint()
        ..shader = const LinearGradient(colors: _ember).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );

    // Padded rim ends.
    for (final x in [left, right]) {
      canvas.drawCircle(Offset(x, bedY), 9, Paint()..color = _ember.last);
      canvas.drawCircle(Offset(x, bedY), 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_TrampolinePainter old) =>
      old.dip != dip || old.lift != lift;
}

class _RegisterLink extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'no_account'.tr(),
          style: const TextStyle(
            color: _brown,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamily: 'MontserratArabic',
          ),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.otpLoginKinetic),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'register'.tr(),
            style: TextStyle(
              color: _ember.last,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ),
      ],
    );
  }
}
