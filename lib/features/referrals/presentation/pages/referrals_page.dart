import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/referrals_cubit.dart';
import '../cubit/referrals_state.dart';
import '../widgets/referral_goals.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

// Gold foil for the invite pass.
const _gold = [Color(0xFFFFE08A), _sun, Color(0xFFFFA42B)];

class ReferralsPage extends StatelessWidget {
  const ReferralsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GetIt.instance<ReferralsCubit>()..loadMyCode(),
      child: const _ReferralsView(),
    );
  }
}

class _ReferralsView extends StatefulWidget {
  const _ReferralsView();

  @override
  State<_ReferralsView> createState() => _ReferralsViewState();
}

class _ReferralsViewState extends State<_ReferralsView> {
  static const String _appLink =
      'https://play.google.com/store/apps/details?id=com.company.kinetic';

  final TextEditingController _codeController = TextEditingController();

  /// Kept here so the scratched foil stays off while the page is open.
  bool _revealed = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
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
                child: BlocConsumer<ReferralsCubit, ReferralsState>(
                  listenWhen: (_, state) =>
                      state is ReferralAttributeSuccess ||
                      state is ReferralAttributeFailure,
                  listener: (context, state) {
                    if (state is ReferralAttributeSuccess) {
                      _codeController.clear();
                      FocusScope.of(context).unfocus();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            backgroundColor: _green,
                            content: Text(
                              'referrals_attribute_success'.tr(
                                namedArgs: {'points': '${state.rewardPoints}'},
                              ),
                            ),
                          ),
                        );
                    } else if (state is ReferralAttributeFailure) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            backgroundColor: _ember.last,
                            content: Text(state.message),
                          ),
                        );
                    }
                  },
                  buildWhen: (_, state) =>
                      state is ReferralsInitial ||
                      state is ReferralsLoading ||
                      state is ReferralsLoaded ||
                      state is ReferralsError,
                  builder: (context, state) {
                    if (state is ReferralsLoading ||
                        state is ReferralsInitial) {
                      return Center(
                        child: CircularProgressIndicator(color: _ember.last),
                      );
                    }
                    if (state is ReferralsError) {
                      return _buildError(context, state.message);
                    }
                    if (state is ReferralsLoaded) {
                      return _buildContent(context, state);
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎈', style: TextStyle(fontSize: 70))
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: -6, end: 6, duration: 1200.ms),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            _EmberButton(
              icon: Icons.refresh_rounded,
              label: 'referrals_retry'.tr(),
              onTap: () => context.read<ReferralsCubit>().loadMyCode(),
              expand: false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, ReferralsLoaded state) {
    final code = state.myCode.code;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _InvitePass(
          code: code,
          revealed: _revealed,
          onReveal: () => setState(() => _revealed = true),
        ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06, end: 0),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _OutlineButton(
                icon: Iconsax.copy,
                label: 'referrals_copy'.tr(),
                onTap: () => _copyCode(context, code),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _EmberButton(
                icon: Iconsax.share,
                label: 'referrals_share'.tr(),
                onTap: () => _shareCode(code),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const ReferralGoals(),
        const _HowItWorks(),
        const SizedBox(height: 26),
        if (state.referralUsed)
          _buildAlreadyUsedCard(context)
        else
          _buildEnterCodeCard(context, state.attributing),
      ],
    );
  }

  Widget _buildEnterCodeCard(BuildContext context, bool attributing) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('🤝', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'referrals_have_code'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    Text(
                      'referrals_have_code_hint'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _codeController,
            enabled: !attributing,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
              color: _ink,
            ),
            decoration: InputDecoration(
              hintText: 'referrals_enter_code_placeholder'.tr(),
              hintStyle: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                color: _brown.withValues(alpha: 0.7),
              ),
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _peach, width: 1.5),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _peach, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _ember.first, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _EmberButton(
            icon: Iconsax.tick_circle,
            label: 'referrals_submit'.tr(),
            loading: attributing,
            onTap: attributing
                ? null
                : () => context.read<ReferralsCubit>().attribute(
                    _codeController.text,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlreadyUsedCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _green.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _green.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Text('✅', style: TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'referrals_already_used_title'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'referrals_already_used_desc'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _brown,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _peach, width: 1.5),
      boxShadow: [
        BoxShadow(
          color: _brown.withValues(alpha: 0.08),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  void _copyCode(BuildContext context, String code) {
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('referrals_copied'.tr())));
  }

  Future<void> _shareCode(String code) async {
    final message =
        '${'referrals_share_message'.tr(namedArgs: {'code': code})}\n\n$_appLink';
    await Share.share(message);
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
              'referrals_title'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('💌', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 1000.ms),
        ],
      ),
    );
  }
}

/// Golden invite pass: the invitation on top and a tear-off stub below
/// that holds the code under a scratch-off foil.
class _InvitePass extends StatelessWidget {
  const _InvitePass({
    required this.code,
    required this.revealed,
    required this.onReveal,
  });

  final String code;
  final bool revealed;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _sun.withValues(alpha: 0.45),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: _gold,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Invitation body.
              Stack(
                children: [
                  PositionedDirectional(
                    end: -10,
                    top: -6,
                    child: Text(
                      '✨',
                      style: TextStyle(
                        fontSize: 70,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '🎟️ ${'referrals_golden_pass'.tr()}',
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: _ember.last,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'referrals_hero_title'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'referrals_hero_subtitle'.tr(),
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _ink.withValues(alpha: 0.75),
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              // Perforation between the pass and its stub.
              const _Perforation(),
              // Stub with the scratch-off code.
              Container(
                color: Colors.white.withValues(alpha: 0.35),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'referrals_your_code'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    Text(
                      'referrals_your_code_hint'.tr(),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _ink.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ScratchCode(
                      code: code,
                      revealed: revealed,
                      onReveal: onReveal,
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

/// Tear line with a half-circle bite on each side.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 13,
          height: 26,
          decoration: const BoxDecoration(
            color: _cream,
            borderRadius: BorderRadiusDirectional.horizontal(
              end: Radius.circular(13),
            ),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 2,
            child: CustomPaint(painter: _PerforationPainter()),
          ),
        ),
        Container(
          width: 13,
          height: 26,
          decoration: const BoxDecoration(
            color: _cream,
            borderRadius: BorderRadiusDirectional.horizontal(
              start: Radius.circular(13),
            ),
          ),
        ),
      ],
    );
  }
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    for (var x = 6.0; x < size.width - 6; x += 11) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => false;
}

/// The code under a gold foil. Drag across it to scratch, or tap to reveal.
class _ScratchCode extends StatefulWidget {
  const _ScratchCode({
    required this.code,
    required this.revealed,
    required this.onReveal,
  });

  final String code;
  final bool revealed;
  final VoidCallback onReveal;

  @override
  State<_ScratchCode> createState() => _ScratchCodeState();
}

class _ScratchCodeState extends State<_ScratchCode> {
  final List<Offset?> _strokes = [];

  void _add(Offset p) {
    if (widget.revealed) return;
    setState(() => _strokes.add(p));
    if (_strokes.length % 8 == 0) HapticFeedback.selectionClick();
    // Enough scratching: clear the rest of the foil.
    if (_strokes.length > 45) _reveal();
  }

  void _reveal() {
    if (widget.revealed) return;
    HapticFeedback.mediumImpact();
    widget.onReveal();
  }

  @override
  Widget build(BuildContext context) {
    final codeBox = Container(
      height: 66,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            widget.code,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: 5,
              color: _ember.last,
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: 66,
      child: Stack(
        fit: StackFit.expand,
        children: [
          codeBox,
          IgnorePointer(
            ignoring: widget.revealed,
            child: AnimatedOpacity(
              opacity: widget.revealed ? 0 : 1,
              duration: const Duration(milliseconds: 380),
              child: GestureDetector(
                onTap: _reveal,
                onPanStart: (d) => _add(d.localPosition),
                onPanUpdate: (d) => _add(d.localPosition),
                onPanEnd: (_) => setState(() => _strokes.add(null)),
                child: CustomPaint(
                  painter: _FoilPainter(List.of(_strokes)),
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: _strokes.isEmpty ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        '🪙 ${'referrals_scratch_hint'.tr()}',
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _ink.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FoilPainter extends CustomPainter {
  _FoilPainter(this.strokes);

  final List<Offset?> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF3E2B8), Color(0xFFE2C383), Color(0xFFF7E9C6)],
        ).createShader(rect),
    );
    // Diagonal glitter lines on the foil.
    final glitter = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        glitter,
      );
    }
    // Scratched parts punch through the foil.
    final eraser = Paint()
      ..blendMode = BlendMode.clear
      ..strokeWidth = 28
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < strokes.length; i++) {
      final a = strokes[i];
      if (a == null) continue;
      final b = i + 1 < strokes.length ? strokes[i + 1] : null;
      if (b == null) {
        canvas.drawCircle(a, 14, eraser..style = PaintingStyle.fill);
        eraser.style = PaintingStyle.stroke;
      } else {
        canvas.drawLine(a, b, eraser);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoilPainter old) => old.strokes.length != strokes.length;
}

/// Three numbered balloons floating over their captions.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('1', 'referrals_step_share'.tr(), _ember),
      ('2', 'referrals_step_join'.tr(), _gold.sublist(1)),
      ('3', 'referrals_step_reward'.tr(), [const Color(0xFF6BD49A), _green]),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'how_it_works'.tr(),
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: _ink,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++)
              Expanded(
                child:
                    _Balloon(
                          number: steps[i].$1,
                          caption: steps[i].$2,
                          colors: steps[i].$3,
                        )
                        .animate(delay: (120 * i).ms)
                        .fadeIn(duration: 300.ms)
                        .moveY(begin: 30, end: 0, curve: Curves.easeOutBack),
              ),
          ],
        ),
      ],
    );
  }
}

class _Balloon extends StatelessWidget {
  const _Balloon({
    required this.number,
    required this.caption,
    required this.colors,
  });

  final String number;
  final String caption;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    // Each balloon bobs on its own rhythm.
    final period = 1200 + int.parse(number) * 230;
    return Column(
      children: [
        Column(
              children: [
                Container(
                  width: 60,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.35, -0.45),
                      radius: 0.9,
                      colors: [
                        Color.lerp(colors.first, Colors.white, 0.35)!,
                        colors.last,
                      ],
                    ),
                    borderRadius: const BorderRadius.all(
                      Radius.elliptical(30, 36),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.last.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    number,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                // Knot and string.
                Container(
                  width: 8,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.last,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(4),
                    ),
                  ),
                ),
                SizedBox(
                  width: 12,
                  height: 26,
                  child: CustomPaint(painter: _StringPainter()),
                ),
              ],
            )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: -4, end: 4, duration: period.ms),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            caption,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _brown,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _StringPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(size.width / 2, 0);
    for (var y = 0.0; y <= size.height; y += 1) {
      path.lineTo(
        size.width / 2 + math.sin(y / size.height * 2 * math.pi) * 3,
        y,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _brown.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => false;
}

class _EmberButton extends StatelessWidget {
  const _EmberButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.loading = false,
    this.expand = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap!();
            },
      child: Container(
        height: 50,
        padding: expand ? null : const EdgeInsets.symmetric(horizontal: 26),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else ...[
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _ember.first, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: _ember.last),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _ember.last,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
