import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _night = Color(0xFF140A05);

/// Real branch photos (Riyadh, Al-Ahsa, Madinah), bundled so the first frame
/// shows instantly and offline.
const welcomeSlides = [
  'assets/imgs/welcome_1.jpg',
  'assets/imgs/welcome_2.jpg',
  'assets/imgs/welcome_3.jpg',
];
const _slideDuration = Duration(seconds: 5);

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  int _slide = 0;
  Timer? _timer;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_slideDuration, (_) {
      if (mounted) setState(() => _slide = (_slide + 1) % welcomeSlides.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final path in welcomeSlides) {
      precacheImage(AssetImage(path), context);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _night,
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is Authenticated || state is Guest) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                // Login screens on top navigate themselves and remove this one.
                if (!context.mounted) return;
                final route = ModalRoute.of(context);
                if (route != null && !route.isActive) return;
                final navigator = Navigator.of(context);
                if (route == null || route.isCurrent) {
                  navigator.pushNamedAndRemoveUntil(
                    AppRoutes.main,
                    (route) => false,
                  );
                  return;
                }
                // A cold-start deep link (gift claim, payment result) is already
                // above us: swap only this route for main so that page survives.
                navigator.replace(
                  oldRoute: route,
                  newRoute: AppRouteGenerator.generateRoute(
                    const RouteSettings(name: AppRoutes.main),
                  ),
                );
              });
            }
          },
          builder: (context, state) {
            if (state is Authenticated ||
                state is Guest ||
                state is AuthLoading) {
              return Center(
                child: CircularProgressIndicator(color: _ember.first),
              );
            }

            final media = MediaQuery.of(context);
            return Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 1200),
                  child: _KenBurnsImage(
                    key: ValueKey(_slide),
                    path: welcomeSlides[_slide],
                  ),
                ),
                const _Scrim(),
                PositionedDirectional(
                  top: media.padding.top + 10,
                  end: 16,
                  child: const _LanguagePill().animate().fadeIn(
                    duration: 400.ms,
                    delay: 200.ms,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      24,
                      24,
                      media.padding.bottom + 20,
                    ),
                    child: _buildContent(context),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    var i = 0;
    Widget enter(Widget child) {
      final delay = (200 + 90 * i++).ms;
      return child
          .animate()
          .fadeIn(delay: delay, duration: 450.ms)
          .slideY(begin: 0.15, delay: delay, curve: Curves.easeOutCubic);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        enter(
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/imgs/kinticcc.jpeg',
                width: 64,
                height: 64,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        enter(
          Text(
            'welcome_tagline'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(height: 8),
        enter(
          Text(
            'welcome_subtitle'.tr(),
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.78),
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 16),
        enter(_SlideDots(count: welcomeSlides.length, active: _slide)),
        const SizedBox(height: 24),
        enter(
          _PressButton(
            label: 'login'.tr(),
            filled: true,
            onTap: () => Navigator.pushNamed(context, AppRoutes.login),
          ),
        ),
        const SizedBox(height: 12),
        enter(
          _PressButton(
            label: 'register'.tr(),
            filled: false,
            onTap: () =>
                Navigator.pushNamed(context, AppRoutes.otpLoginKinetic),
          ),
        ),
        const SizedBox(height: 8),
        enter(
          Center(
            child: TextButton(
              onPressed: () => context.read<AuthCubit>().enterAsGuest(),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'continue_as_guest'.tr(),
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One slide, slowly zooming in while it is on screen.
class _KenBurnsImage extends StatelessWidget {
  const _KenBurnsImage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Image.asset(path, fit: BoxFit.cover).animate().scaleXY(
        begin: 1.0,
        end: 1.12,
        duration: _slideDuration + const Duration(milliseconds: 1200),
        curve: Curves.linear,
      ),
    );
  }
}

/// Darkens the top for the status bar and the bottom for the text.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.35),
            Colors.transparent,
            _night.withValues(alpha: 0.75),
            _night.withValues(alpha: 0.97),
          ],
          stops: const [0.0, 0.25, 0.55, 0.8],
        ),
      ),
    );
  }
}

class _SlideDots extends StatelessWidget {
  const _SlideDots({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsetsDirectional.only(end: 6),
            width: i == active ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: i == active
                  ? _ember.first
                  : Colors.white.withValues(alpha: 0.35),
            ),
          ),
      ],
    );
  }
}

/// Glass pill that flips between Arabic and English.
class _LanguagePill extends StatelessWidget {
  const _LanguagePill();

  @override
  Widget build(BuildContext context) {
    final isAr = context.locale.languageCode == 'ar';
    return GestureDetector(
      onTap: () => context.setLocale(Locale(isAr ? 'en' : 'ar')),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: Colors.black.withValues(alpha: 0.25),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, size: 17, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              isAr ? 'English' : 'العربية',
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PressButton extends StatefulWidget {
  const _PressButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  State<_PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<_PressButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 56,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            gradient: widget.filled
                ? const LinearGradient(colors: _ember)
                : null,
            color: widget.filled ? null : Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: widget.filled
                ? null
                : Border.all(
                    color: Colors.white.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
            boxShadow: widget.filled
                ? [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
