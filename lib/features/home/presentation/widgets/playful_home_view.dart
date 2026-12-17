import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconsax/iconsax.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../cubit/home_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import 'events_banner.dart';
import 'home_shared.dart';

const _cream = kPlayfulCream;
const _sun = Color(0xFFFFC23D);

/// Home screen, "Playful" style: made for a family entertainment brand. Rolling wave
/// header, floating confetti, bouncing bubble buttons and sticker-style
/// section titles with elastic entrances.
class PlayfulHomeView extends StatelessWidget {
  const PlayfulHomeView({super.key, required this.state});

  final HomeLoaded state;

  @override
  Widget build(BuildContext context) {
    final sections = buildHomeSections(
      context,
      state,
      whatsappButtonBuilder: (onTap) => _BubbleWhatsApp(onTap: onTap),
      activitiesBannerBuilder: (count) => PlayfulEventsBanner(count: count),
    );

    return ColoredBox(
      color: _cream,
      child: RefreshIndicator(
        onRefresh: () => refreshHome(context),
        color: AppColors.primaryRed,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            // Bubbles share the header's sliver so they paint above the wave.
            const SliverToBoxAdapter(
              child: Stack(children: [_WaveHeader(), _BubbleActions()]),
            ),
            for (var i = 0; i < sections.length; i++)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 26),
                  child: _PlayfulSection(spec: sections[i], index: i),
                ),
              ),
            if (isHomeEmpty(state))
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🎈', style: TextStyle(fontSize: 64))
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .moveY(
                            begin: 0,
                            end: -14,
                            duration: 1200.ms,
                            curve: Curves.easeInOut,
                          ),
                      const SizedBox(height: 12),
                      Text(
                        'no_content_available'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 150)),
          ],
        ),
      ),
    );
  }
}

class _WaveHeader extends StatefulWidget {
  const _WaveHeader();

  static double heightOf(BuildContext context) =>
      290 + MediaQuery.of(context).padding.top;

  @override
  State<_WaveHeader> createState() => _WaveHeaderState();
}

class _WaveHeaderState extends State<_WaveHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final title = 'what_would_you_like_to_book_today'.tr().split(' ');

    return SizedBox(
      height: _WaveHeader.heightOf(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: PlayfulWavePainter(_c.value)),
          ),
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: PlayfulConfettiPainter(_c.value)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 12, 20, 70),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      height: 40,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                        child: Image.asset('assets/imgs/kinetic.png'),
                      ),
                    ).animate().scale(
                      begin: const Offset(0.3, 0.3),
                      curve: Curves.elasticOut,
                      duration: 1200.ms,
                    ),
                    const Spacer(),
                    HomeUserBuilder(
                      builder: (context, _, points) => PressableScale(
                        onTap: () => openLoyalty(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _sun,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('⭐', style: TextStyle(fontSize: 15))
                                  .animate(onPlay: (c) => c.repeat())
                                  .rotate(duration: 3.seconds),
                              const SizedBox(width: 6),
                              Text(
                                formatPoints(points),
                                style: const TextStyle(
                                  color: Color(0xFF5A2D00),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ).animate().slideY(
                      begin: -2,
                      curve: Curves.bounceOut,
                      duration: 900.ms,
                      delay: 200.ms,
                    ),
                    const SizedBox(width: 10),
                    HomeUnreadBuilder(
                      builder: (context, unread) => PressableScale(
                        onTap: () => openNotifications(context),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(
                                    Iconsax.notification_bing,
                                    color: AppColors.primaryRed,
                                    size: 22,
                                  )
                                  .animate(onPlay: (c) => c.repeat())
                                  .rotate(
                                    begin: 0,
                                    end: 0.06,
                                    duration: 150.ms,
                                    delay: 2.seconds,
                                  )
                                  .then()
                                  .rotate(
                                    begin: 0,
                                    end: -0.12,
                                    duration: 150.ms,
                                  )
                                  .then()
                                  .rotate(
                                    begin: 0,
                                    end: 0.06,
                                    duration: 150.ms,
                                  ),
                              if (unread > 0)
                                PositionedDirectional(
                                  top: -4,
                                  end: -4,
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.deepRed,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: Text(
                                      unread > 9 ? '9+' : '$unread',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ).animate().slideY(
                      begin: -2,
                      curve: Curves.bounceOut,
                      duration: 900.ms,
                      delay: 320.ms,
                    ),
                  ],
                ),
                const Spacer(),
                HomeUserBuilder(
                      builder: (context, firstName, _) => Text(
                        firstName == null
                            ? '${greetingKey().tr()} 🎉'
                            : '${'hi'.tr()} $firstName 🎉',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                    .animate()
                    .fadeIn(delay: 300.ms)
                    .slideX(begin: 0.2, curve: Curves.easeOutBack),
                const SizedBox(height: 6),
                // Each word pops in on its own beat.
                Wrap(
                  spacing: 7,
                  children: [
                    for (var i = 0; i < title.length; i++)
                      Text(
                            title[i],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              height: 1.2,
                              fontWeight: FontWeight.w900,
                              shadows: [
                                Shadow(
                                  color: Color(0x40000000),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                          )
                          .animate(delay: (450 + i * 110).ms)
                          .fadeIn(duration: 200.ms)
                          .scale(
                            begin: const Offset(0.2, 0.2),
                            curve: Curves.elasticOut,
                            duration: 1100.ms,
                          )
                          .rotate(
                            begin: i.isEven ? -0.08 : 0.08,
                            end: 0,
                            curve: Curves.elasticOut,
                            duration: 1100.ms,
                          ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BubbleActions extends StatelessWidget {
  const _BubbleActions();

  @override
  Widget build(BuildContext context) {
    final actions = HomeQuickAction.all;
    return Padding(
      padding: EdgeInsets.only(
        top: _WaveHeader.heightOf(context) - 50,
        bottom: 20,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < actions.length; i++)
              _Bubble(action: actions[i], index: i),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.action, required this.index});

  final HomeQuickAction action;
  final int index;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () => action.onTap(context),
      pressedScale: 0.86,
      child:
          SizedBox(
                width: 104,
                child: Column(
                  children: [
                    Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: action.colors,
                            ),
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: [
                              BoxShadow(
                                color: action.colors.last.withValues(
                                  alpha: 0.4,
                                ),
                                blurRadius: 18,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Glossy highlight like a toy balloon.
                              Positioned(
                                top: 10,
                                left: 16,
                                child: Container(
                                  width: 22,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              Icon(action.icon, color: Colors.white, size: 34),
                            ],
                          ),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(
                          begin: 0,
                          end: -7,
                          delay: (index * 350).ms,
                          duration: 1500.ms,
                          curve: Curves.easeInOut,
                        ),
                    const SizedBox(height: 10),
                    Text(
                      action.labelKey.tr(),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        color: Color(0xFF3A1D00),
                      ),
                    ),
                  ],
                ),
              )
              .animate(delay: (700 + index * 150).ms)
              .scale(
                begin: const Offset(0, 0),
                curve: Curves.elasticOut,
                duration: 1200.ms,
              )
              .fadeIn(duration: 200.ms),
    );
  }
}

class _PlayfulSection extends StatelessWidget {
  const _PlayfulSection({required this.spec, required this.index});

  final HomeSectionSpec spec;
  final int index;

  static const _stickerColors = [
    Color(0xFFFF5E00),
    Color(0xFF7C4DFF),
    Color(0xFF00B894),
    Color(0xFFE10050),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _stickerColors[index % _stickerColors.length];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!spec.hasOwnHeader) ...[
          Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(22),
                              topRight: Radius.circular(14),
                              bottomLeft: Radius.circular(14),
                              bottomRight: Radius.circular(22),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(alpha: 0.4),
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Icon(spec.icon, color: Colors.white, size: 22),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .rotate(
                          begin: -0.05,
                          end: 0.05,
                          duration: 1400.ms,
                          curve: Curves.easeInOut,
                        ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Transform.rotate(
                            angle: -0.025,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: color, width: 2),
                              ),
                              child: Text(
                                spec.titleKey!.tr(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            spec.subtitleKey!.tr(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF8A6A4A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (spec.trailing != null) spec.trailing!,
                  ],
                ),
              )
              .animate()
              .fadeIn(duration: 300.ms)
              .slideX(begin: 0.3, curve: Curves.elasticOut, duration: 1200.ms),
          const SizedBox(height: 14),
        ],
        spec.child
            .animate(delay: (index * 70 + 120).ms)
            .fadeIn(duration: 400.ms)
            .scale(
              begin: const Offset(0.9, 0.9),
              curve: Curves.easeOutBack,
              duration: 700.ms,
            ),
      ],
    );
  }
}

class _BubbleWhatsApp extends StatelessWidget {
  const _BubbleWhatsApp({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.85,
      child:
          Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x5525D366), offset: Offset(0, 4)),
                  ],
                ),
                child: const Center(
                  child: FaIcon(
                    FontAwesomeIcons.whatsapp,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(
                begin: 1,
                end: 1.08,
                duration: 800.ms,
                curve: Curves.easeInOut,
              ),
    );
  }
}
