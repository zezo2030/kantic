import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:get_it/get_it.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/constants/animation_constants.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/presentation/widgets/custom_button.dart';
import '../../../branches/presentation/cubit/branches_cubit.dart';
import '../../../branches/presentation/cubit/branches_state.dart';
import '../../../branches/data/branches_repository.dart';
import '../../../branches/data/branches_api.dart';
import '../../../home/domain/entities/branch_entity.dart';
import '../cubit/loyalty_cubit.dart';
import '../cubit/loyalty_state.dart';
import '../../domain/entities/loyalty_entity.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _green = Color(0xFF2E9E5B);

class LoyaltyScreen extends StatelessWidget {
  const LoyaltyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => GetIt.instance<LoyaltyCubit>()..loadLoyaltyInfo(),
        ),
        BlocProvider(
          create: (_) => BranchesCubit(
            repository: BranchesRepositoryImpl(api: BranchesApi()),
          )..loadAll(),
        ),
      ],
      child: const _LoyaltyScreenContent(),
    );
  }
}

class _LoyaltyScreenContent extends StatelessWidget {
  const _LoyaltyScreenContent();

  LoyaltyInfoEntity? _infoOf(LoyaltyState s) {
    if (s is LoyaltyLoaded) return s.info;
    if (s is LoyaltyRedeemLoading) return s.info;
    if (s is LoyaltyRedeemSuccess) return s.info;
    if (s is LoyaltyRedeemError) return s.info;
    return null;
  }

  void _showBranchSelectionSheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => BlocProvider.value(
        value: BranchesCubit(
          repository: BranchesRepositoryImpl(api: BranchesApi()),
        )..loadAll(),
        child: _BranchSelectionSheet(
          onBranchSelected: (branchId) {
            Navigator.of(sheetContext).pop();
            context.read<LoyaltyCubit>().redeemTicket(branchId: branchId);
          },
        ),
      ),
    );
  }

  void _showRedeemSuccessDialog(
    BuildContext context,
    RedeemTicketResult ticket,
  ) {
    HapticFeedback.heavyImpact();
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => _RedeemSuccessDialog(ticket: ticket),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: BlocConsumer<LoyaltyCubit, LoyaltyState>(
            listener: (context, state) {
              if (state is LoyaltyRedeemSuccess) {
                _showRedeemSuccessDialog(context, state.ticket);
              } else if (state is LoyaltyRedeemError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            builder: (context, state) {
              final cubit = context.read<LoyaltyCubit>();
              final info = _infoOf(state);
              return RefreshIndicator(
                color: _ember.last,
                onRefresh: cubit.loadLoyaltyInfo,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: _TopBar()),
                    if (info != null) ...[
                      SliverToBoxAdapter(child: _QuestMap(info: info)),
                      SliverToBoxAdapter(
                        child: _RedeemButton(
                          info: info,
                          loading: state is LoyaltyRedeemLoading,
                          onTap: () => _showBranchSelectionSheet(context),
                        ),
                      ),
                      const SliverToBoxAdapter(child: _HistoryTitle()),
                      if (info.transactions.isEmpty)
                        const SliverToBoxAdapter(child: _EmptyHistory())
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                          sliver: SliverList.builder(
                            itemCount: info.transactions.length,
                            itemBuilder: (context, i) =>
                                _LogRow(
                                      tx: info.transactions[i],
                                      first: i == 0,
                                      last: i == info.transactions.length - 1,
                                    )
                                    .animate(delay: (40 * math.min(i, 10)).ms)
                                    .fadeIn(duration: 250.ms),
                          ),
                        ),
                    ] else if (state is LoyaltyError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ErrorState(
                          message: state.message,
                          onRetry: cubit.loadLoyaltyInfo,
                        ),
                      )
                    else
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(color: _ember.last),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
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
              'loyalty_program'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('⭐', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(0.85, 0.85),
                end: const Offset(1.1, 1.1),
                duration: 900.ms,
              ),
        ],
      ),
    );
  }
}

/// Game-style level map: a winding road from 0 to one ticket, a checkpoint
/// every fifth of the way and a runner standing at the current points.
class _QuestMap extends StatelessWidget {
  const _QuestMap({required this.info});

  final LoyaltyInfoEntity info;

  static const _checkpoints = 5;

  @override
  Widget build(BuildContext context) {
    final per = math.max(info.pointsPerTicket, 1);
    final ready = info.points ~/ per;
    final remainder = info.points % per;
    final progress = ready > 0 ? 1.0 : remainder / per;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: info.points.toDouble()),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: _ember).createShader(r),
                  child: Text(
                    '${v.round()}',
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'pts'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _cream,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _peach, width: 1.5),
                ),
                child: Text(
                  ready > 0
                      ? '🎟️ ×$ready  ${'tickets_ready'.tr()}'
                      : 'loyalty_per_ticket_short'.tr(args: ['$per']),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 170,
            child: LayoutBuilder(
              builder: (context, c) {
                final size = Size(c.maxWidth, c.maxHeight);
                final metric = _road(size, rtl).computeMetrics().first;
                Offset at(double f) =>
                    metric.getTangentForOffset(metric.length * f)!.position;

                return TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 1400),
                  curve: Curves.easeInOutCubic,
                  builder: (context, p, _) {
                    final runner = at(p);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RoadPainter(
                              road: _road(size, rtl),
                              progress: p,
                            ),
                          ),
                        ),
                        for (var i = 0; i <= _checkpoints; i++)
                          _checkpoint(
                            at(i / _checkpoints),
                            i,
                            per * i ~/ _checkpoints,
                            reached: p >= i / _checkpoints - 0.001,
                          ),
                        // The runner hops gently while standing on the road.
                        Positioned(
                          left: runner.dx - 18,
                          top: runner.dy - 46,
                          child: SizedBox(
                            width: 36,
                            // The emoji runs right; mirror it when the road
                            // runs right-to-left.
                            child:
                                Transform.flip(
                                      flipX: rtl,
                                      child: Text(
                                        ready > 0 ? '🥳' : '🏃',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 28),
                                      ),
                                    )
                                    .animate(
                                      onPlay: (c) => c.repeat(reverse: true),
                                    )
                                    .moveY(begin: 0, end: -5, duration: 500.ms),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Text(
                  ready > 0 ? '🎉' : '🚩',
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ready > 0
                        ? 'ready_to_redeem'.tr()
                        : 'loyalty_points_to_go'.tr(
                            args: ['${per - remainder}'],
                          ),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _checkpoint(Offset o, int i, int points, {required bool reached}) {
    final last = i == _checkpoints;
    final d = last ? 46.0 : 26.0;
    return Positioned(
      left: o.dx - d / 2,
      top: o.dy - d / 2,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: reached || last
                  ? const LinearGradient(colors: _ember)
                  : null,
              color: reached || last ? null : Colors.white,
              border: Border.all(
                color: reached || last ? Colors.white : _peach,
                width: 3,
              ),
              boxShadow: last
                  ? [
                      BoxShadow(
                        color: _ember.last.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: last
                ? const Text('🎟️', style: TextStyle(fontSize: 20))
                : (reached
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : null),
          ),
          const SizedBox(height: 2),
          Text(
            '$points',
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: reached ? _ember.last : _brown.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  /// An S-shaped road crossing the box, starting on the reading-start side.
  static Path _road(Size s, bool rtl) {
    double x(double f) => rtl ? s.width * (1 - f) : s.width * f;
    final top = 30.0;
    final bottom = s.height - 34;
    return Path()
      ..moveTo(x(0.06), bottom)
      ..cubicTo(x(0.3), bottom, x(0.2), top, x(0.5), top + 30)
      ..cubicTo(x(0.8), top + 60, x(0.7), bottom - 10, x(0.9), top + 10);
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.road, required this.progress});

  final Path road;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      road,
      Paint()
        ..color = _peach
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );
    // Dashed centre line on the part still to travel.
    final metric = road.computeMetrics().first;
    for (var d = metric.length * progress; d < metric.length; d += 14) {
      canvas.drawPath(
        metric.extractPath(d, math.min(d + 6, metric.length)),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
    }
    if (progress <= 0) return;
    final done = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(
      done,
      Paint()
        ..shader = const LinearGradient(
          colors: _ember,
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.progress != progress;
}

class _RedeemButton extends StatelessWidget {
  const _RedeemButton({
    required this.info,
    required this.loading,
    required this.onTap,
  });

  final LoyaltyInfoEntity info;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = info.canRedeem && !loading;
    final button = GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 56,
        decoration: BoxDecoration(
          gradient: enabled ? const LinearGradient(colors: _ember) : null,
          color: enabled ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: enabled ? null : Border.all(color: _peach, width: 1.5),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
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
            else
              Icon(
                enabled ? Iconsax.ticket_star5 : Iconsax.lock_1,
                color: enabled ? Colors.white : _brown,
                size: 22,
              ),
            const SizedBox(width: 10),
            Text(
              loading ? 'loading'.tr() : 'redeem_free_ticket'.tr(),
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: enabled || loading ? Colors.white : _brown,
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
      child: enabled
          ? button
                .animate(onPlay: (c) => c.repeat())
                .shimmer(
                  delay: 1500.ms,
                  duration: 1200.ms,
                  color: Colors.white.withValues(alpha: 0.35),
                )
          : button,
    );
  }
}

class _HistoryTitle extends StatelessWidget {
  const _HistoryTitle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        'loyalty_history'.tr(),
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 17,
          fontWeight: FontWeight.w900,
          color: _ink,
        ),
      ),
    );
  }
}

/// One line of the points log; consecutive lines join into a single card.
class _LogRow extends StatelessWidget {
  const _LogRow({required this.tx, required this.first, required this.last});

  final LoyaltyTransactionEntity tx;
  final bool first;
  final bool last;

  static bool _positive(LoyaltyTransactionType t) => switch (t) {
    LoyaltyTransactionType.redeemTicket ||
    LoyaltyTransactionType.penalty ||
    LoyaltyTransactionType.burn => false,
    _ => true,
  };

  static String _label(LoyaltyTransactionType t) => switch (t) {
    LoyaltyTransactionType.earn => 'loyalty_earn'.tr(),
    LoyaltyTransactionType.redeemTicket => 'loyalty_redeem_ticket'.tr(),
    LoyaltyTransactionType.bonus => 'loyalty_bonus'.tr(),
    LoyaltyTransactionType.penalty => 'loyalty_penalty'.tr(),
    LoyaltyTransactionType.refund => 'loyalty_refund'.tr(),
    LoyaltyTransactionType.burn => 'loyalty_burn'.tr(),
    _ => 'loyalty_transaction'.tr(),
  };

  static String _emoji(LoyaltyTransactionType t) => switch (t) {
    LoyaltyTransactionType.earn => '⭐',
    LoyaltyTransactionType.redeemTicket => '🎟️',
    LoyaltyTransactionType.bonus => '🎁',
    LoyaltyTransactionType.penalty => '⚠️',
    LoyaltyTransactionType.refund => '↩️',
    LoyaltyTransactionType.burn => '🔥',
    _ => '✨',
  };

  @override
  Widget build(BuildContext context) {
    final positive = _positive(tx.type);
    final color = positive ? _green : _ember.last;
    final local = tx.createdAt.toLocal();
    final lang = context.locale.languageCode;
    final date =
        '${local.day} ${DateFormat('MMMM', lang).format(local)} ${local.year}';
    const r = Radius.circular(22);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: first ? r : Radius.zero,
          bottom: last ? r : Radius.zero,
        ),
      ),
      padding: EdgeInsets.fromLTRB(14, first ? 14 : 0, 14, last ? 14 : 0),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _emoji(tx.type),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _label(tx.type),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    Text(
                      date,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${positive ? '+' : '-'}${tx.points.abs()}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'pts'.tr(),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          if (!last)
            const Padding(
              padding: EdgeInsetsDirectional.only(
                start: 52,
                top: 12,
                bottom: 12,
              ),
              child: Divider(height: 1, color: _peach),
            ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 16, 32, 60),
      child: Column(
        children: [
          const Text('⭐', style: TextStyle(fontSize: 48))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.06, end: 0.06, duration: 1100.ms),
          const SizedBox(height: 12),
          Text(
            'no_loyalty_transactions'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'loyalty_transactions_empty_desc'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _brown,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.warning_2,
              size: 40,
              color: Colors.redAccent,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Iconsax.refresh, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'retry'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchSelectionSheet extends StatefulWidget {
  final void Function(String branchId) onBranchSelected;

  const _BranchSelectionSheet({required this.onBranchSelected});

  @override
  State<_BranchSelectionSheet> createState() => _BranchSelectionSheetState();
}

class _BranchSelectionSheetState extends State<_BranchSelectionSheet> {
  String? _selectedBranchId;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.borderLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Iconsax.ticket,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'select_branch'.tr(),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'select_branch_for_ticket'.tr(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.luxurySurfaceVariant,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'search_branch'.tr(),
                  prefixIcon: const Icon(
                    Iconsax.search_normal_1,
                    color: AppColors.textHint,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: BlocBuilder<BranchesCubit, BranchesState>(
              builder: (context, state) {
                if (state.loading) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryRed,
                    ),
                  );
                }

                if (state.error != null) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.error!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () =>
                              context.read<BranchesCubit>().loadAll(),
                          icon: const Icon(Iconsax.refresh),
                          label: Text('retry'.tr()),
                        ),
                      ],
                    ),
                  );
                }

                final branches = state.branches
                    .where(
                      (b) =>
                          b.nameAr.contains(_searchQuery) ||
                          b.nameEn.toLowerCase().contains(
                            _searchQuery.toLowerCase(),
                          ) ||
                          b.location.contains(_searchQuery),
                    )
                    .toList();

                if (branches.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Iconsax.search_normal_1,
                          size: 48,
                          color: AppColors.textHint,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'no_branches_found'.tr(),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: branches.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final branch = branches[index];
                    final isSelected = _selectedBranchId == branch.id;
                    return _BranchListItem(
                      branch: branch,
                      isSelected: isSelected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedBranchId = branch.id);
                      },
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Row(
              children: [
                Expanded(
                  child: CustomOutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    text: 'cancel',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: CustomButton(
                    onPressed: _selectedBranchId != null
                        ? () => widget.onBranchSelected(_selectedBranchId!)
                        : null,
                    text: 'confirm',
                    icon: const Icon(
                      Iconsax.ticket,
                      color: Colors.white,
                      size: 20,
                    ),
                    useGradient: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchListItem extends StatelessWidget {
  final BranchEntity branch;
  final bool isSelected;
  final VoidCallback onTap;

  const _BranchListItem({
    required this.branch,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${branch.nameAr}, ${branch.location}',
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRed.withOpacity(0.08)
                : AppColors.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppColors.primaryRed : AppColors.borderLight,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primaryRed.withOpacity(0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryRed.withOpacity(0.15)
                      : AppColors.luxurySurfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Iconsax.building_3,
                  color: isSelected
                      ? AppColors.primaryRed
                      : AppColors.textSecondary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.nameAr,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isSelected
                            ? AppColors.primaryRed
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Iconsax.location,
                          size: 14,
                          color: AppColors.textHint,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            branch.location,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: AppColors.primaryRed,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Iconsax.tick_circle,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RedeemSuccessDialog extends StatefulWidget {
  final RedeemTicketResult ticket;

  const _RedeemSuccessDialog({required this.ticket});

  @override
  State<_RedeemSuccessDialog> createState() => _RedeemSuccessDialogState();
}

class _RedeemSuccessDialogState extends State<_RedeemSuccessDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1.0, curve: AnimationConstants.luxuryCurve),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: AppColors.successColor.withOpacity(0.3),
                blurRadius: 40,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: AppColors.successGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.successColor.withOpacity(0.4),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Iconsax.tick_circle,
                    size: 56,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  children: [
                    Text(
                      'ticket_redeemed_success'.tr(),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ticket_redeemed_desc'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (widget.ticket.qrCode != null) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.luxurySurfaceVariant,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Iconsax.scan_barcode,
                              size: 80,
                              color: AppColors.textPrimary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.ticket.ticketId ?? '',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FadeTransition(
                opacity: _fadeAnimation,
                child: SizedBox(
                  width: double.infinity,
                  child: CustomButton(
                    onPressed: () => Navigator.of(context).pop(),
                    text: 'close',
                    useGradient: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
