import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:get_it/get_it.dart';

import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../domain/entities/wallet_entity.dart';
import '../../domain/entities/wallet_transaction_entity.dart';
import '../cubit/wallet_cubit.dart';
import '../cubit/wallet_state.dart';
import 'wallet_recharge_screen.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

String _plain(double v) =>
    v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

bool _ok(WalletTransactionEntity t) =>
    t.status == WalletTransactionStatus.success;

bool _in(WalletTransactionEntity t) => t.type == WalletTransactionType.deposit;

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          GetIt.instance<WalletCubit>()..loadWalletWithTransactions(),
      child: const _WalletView(),
    );
  }
}

class _WalletView extends StatefulWidget {
  const _WalletView();

  @override
  State<_WalletView> createState() => _WalletViewState();
}

class _WalletViewState extends State<_WalletView> {
  /// null = all, otherwise only that transaction type.
  WalletTransactionType? _type;

  void _openRecharge([int? amount]) {
    HapticFeedback.lightImpact();
    final walletCubit = context.read<WalletCubit>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: walletCubit,
          child: WalletRechargeScreen(initialAmount: amount),
        ),
      ),
    ).then((_) {
      if (walletCubit.state is! WalletLoading) {
        walletCubit.loadWalletWithTransactions();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: BlocConsumer<WalletCubit, WalletState>(
            listener: (context, state) {
              if (state is WalletError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            builder: (context, state) {
              final cubit = context.read<WalletCubit>();
              return RefreshIndicator(
                color: _ember.last,
                onRefresh: () => cubit.loadWalletWithTransactions(),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: _TopBar()),
                    if (state is WalletLoaded)
                      ..._content(state)
                    else if (state is WalletError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ErrorState(
                          message: state.message,
                          onRetry: cubit.loadWalletWithTransactions,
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

  List<Widget> _content(WalletLoaded state) {
    // Walk back from the current balance to know what it was after each one.
    final after = <String, double>{};
    var running = state.wallet.balance;
    for (final t in state.transactions) {
      after[t.id] = running;
      if (_ok(t)) running += _in(t) ? -t.amount : t.amount;
    }

    final txs = _type == null
        ? state.transactions
        : state.transactions.where((t) => t.type == _type).toList();
    final days = <DateTime, List<WalletTransactionEntity>>{};
    for (final t in txs) {
      final d = t.createdAt.toLocal();
      days.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(t);
    }
    final groups = days.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    return [
      SliverToBoxAdapter(child: _SunBalance(wallet: state.wallet)),
      SliverToBoxAdapter(child: _Stickers(wallet: state.wallet)),
      SliverToBoxAdapter(child: _TopUpStrip(onPick: _openRecharge)),
      SliverToBoxAdapter(
        child: _ChatHeader(
          selected: _type,
          onChanged: (t) {
            HapticFeedback.selectionClick();
            setState(() => _type = t);
          },
        ),
      ),
      if (state.isLoadingTransactions)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: _ember.last)),
          ),
        )
      else if (txs.isEmpty)
        const SliverToBoxAdapter(child: _EmptyStatement())
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          sliver: SliverList.builder(
            itemCount: groups.length,
            itemBuilder: (context, i) => _DayThread(
              day: groups[i].key,
              items: groups[i].value,
              balanceAfter: after,
            ),
          ),
        ),
    ];
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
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
          Expanded(
            child: Text(
              'my_wallet'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

/// The balance inside an ember sun whose rays turn slowly.
class _SunBalance extends StatelessWidget {
  const _SunBalance({required this.wallet});

  final WalletEntity wallet;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const SizedBox(
                width: 260,
                height: 260,
                child: CustomPaint(painter: _RaysPainter()),
              )
              .animate(onPlay: (c) => c.repeat())
              .rotate(begin: 0, end: 1, duration: 40.seconds),
          Container(
            width: 184,
            height: 184,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _ember,
              ),
              border: Border.all(color: Colors.white, width: 6),
              boxShadow: [
                BoxShadow(
                  color: _ember.last.withValues(alpha: 0.35),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'wallet_current_balance'.tr(),
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: wallet.balance),
                  duration: const Duration(milliseconds: 1000),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      v == wallet.balance ? _plain(v) : v.toStringAsFixed(0),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 50,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    wallet.currency.tr(),
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: _ember.last,
                    ),
                  ),
                ),
              ],
            ),
          ).animate().scale(
            begin: const Offset(0.7, 0.7),
            end: const Offset(1, 1),
            duration: 500.ms,
            curve: Curves.easeOutBack,
          ),
          // A few floating sparkles around the sun.
          for (final s in const [
            (Alignment(-0.82, -0.72), '✨', 0),
            (Alignment(0.86, -0.5), '🪙', 300),
            (Alignment(-0.78, 0.78), '🪙', 600),
            (Alignment(0.8, 0.82), '✨', 900),
          ])
            Align(
              alignment: s.$1,
              child: Text(s.$2, style: const TextStyle(fontSize: 22))
                  .animate(
                    delay: s.$3.ms,
                    onPlay: (c) => c.repeat(reverse: true),
                  )
                  .moveY(begin: -4, end: 4, duration: 1300.ms),
            ),
        ],
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      const half = math.pi / n * 0.45;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - half), c.dy + r * math.sin(a - half))
        ..lineTo(c.dx + r * math.cos(a + half), c.dy + r * math.sin(a + half))
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = (i.isEven ? _sun : _ember.first).withValues(alpha: 0.22),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Two slightly tilted stickers: money added and money spent.
class _Stickers extends StatelessWidget {
  const _Stickers({required this.wallet});

  final WalletEntity wallet;

  @override
  Widget build(BuildContext context) {
    final cur = wallet.currency.tr();

    Widget sticker({
      required double tilt,
      required Color bg,
      required Color fg,
      required String emoji,
      required String label,
      required String value,
    }) {
      return Expanded(
        child: Transform.rotate(
          angle: tilt,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: _brown.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: fg.withValues(alpha: 0.75),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          value,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: fg,
                          ),
                        ),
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      child: Row(
        children: [
          sticker(
            tilt: -0.035,
            bg: _sun,
            fg: _ink,
            emoji: '📥',
            label: 'wallet_in'.tr(),
            value: formatWalletMoneyWithSign(wallet.totalEarned, cur, '+'),
          ),
          const SizedBox(width: 12),
          sticker(
            tilt: 0.035,
            bg: _peach,
            fg: _ember.last,
            emoji: '🛍️',
            label: 'wallet_out'.tr(),
            value: formatWalletMoneyWithSign(wallet.totalSpent, cur, '-'),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms, duration: 300.ms).slideY(begin: 0.2);
  }
}

/// "Top up" pill followed by quick-amount chips.
class _TopUpStrip extends StatelessWidget {
  const _TopUpStrip({required this.onPick});

  final void Function([int? amount]) onPick;

  static const _amounts = [50, 100, 200, 500];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: onPick,
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(27),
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
                  const Icon(
                    Iconsax.wallet_add_1,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'recharge_wallet'.tr(),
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
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'wallet_quick_topup'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _brown,
                ),
              ),
              const SizedBox(width: 10),
              for (var i = 0; i < _amounts.length; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onPick(_amounts[i]),
                    child: Container(
                      height: 36,
                      margin: const EdgeInsetsDirectional.only(start: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _peach, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${_amounts[i]}',
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _ember.last,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.selected, required this.onChanged});

  final WalletTransactionType? selected;
  final ValueChanged<WalletTransactionType?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(WalletTransactionType? value, String label) {
      final on = selected == value;
      return GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsetsDirectional.only(start: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: on ? _ember.last : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? _ember.last : _peach, width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: on ? Colors.white : _brown,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'transaction_history'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          chip(null, 'all'.tr()),
          chip(WalletTransactionType.deposit, 'deposit'.tr()),
          chip(WalletTransactionType.withdrawal, 'withdrawal'.tr()),
        ],
      ),
    );
  }
}

/// One day of the statement as a chat: a centred date chip, money in as
/// bubbles on the start side, money out on the end side.
class _DayThread extends StatelessWidget {
  const _DayThread({
    required this.day,
    required this.items,
    required this.balanceAfter,
  });

  final DateTime day;
  final List<WalletTransactionEntity> items;
  final Map<String, double> balanceAfter;

  String _label(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'today'.tr();
    if (diff == 1) return 'yesterday'.tr();
    final lang = context.locale.languageCode;
    return '${DateFormat('EEEE', lang).format(day)} ${day.day} '
        '${DateFormat('MMMM', lang).format(day)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: _peach,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _label(context),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: _brown,
              ),
            ),
          ),
        ),
        for (final t in items)
          _Bubble(tx: t, balanceAfter: balanceAfter[t.id])
              .animate()
              .fadeIn(duration: 250.ms)
              .slideX(begin: _in(t) ? 0.08 : -0.08, end: 0),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.tx, required this.balanceAfter});

  final WalletTransactionEntity tx;
  final double? balanceAfter;

  @override
  Widget build(BuildContext context) {
    final deposit = _in(tx);
    final ok = _ok(tx);
    final local = tx.createdAt.toLocal();
    // Isolated LTR so "8:18 PM" doesn't get reordered inside Arabic text.
    final time = '\u2066${DateFormat('h:mm a', 'en').format(local)}\u2069';
    final method = tx.method?.trim() ?? '';
    final methodKey = 'wallet_method_${method.toLowerCase()}';
    final methodLabel = methodKey.tr() == methodKey ? method : methodKey.tr();
    final title = deposit ? 'deposit'.tr() : 'withdrawal'.tr();

    final bg = !ok ? Colors.white : (deposit ? _sun : Colors.white);
    final amountColor = !ok ? _brown : (deposit ? _ink : _ember.last);
    const tail = Radius.circular(6);
    const round = Radius.circular(22);

    return Align(
      alignment: deposit
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadiusDirectional.only(
              topStart: round,
              topEnd: round,
              bottomStart: deposit ? tail : round,
              bottomEnd: deposit ? round : tail,
            ),
            border: deposit && ok
                ? null
                : Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    deposit ? '💰 ' : '🛒 ',
                    style: const TextStyle(fontSize: 13),
                  ),
                  Flexible(
                    child: Text(
                      methodLabel.isEmpty ? title : '$title · $methodLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: deposit && ok
                            ? _ink.withValues(alpha: 0.75)
                            : _brown,
                      ),
                    ),
                  ),
                  if (!ok) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'failed'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                formatWalletMoneyWithSign(
                  tx.amount,
                  'currency'.tr(),
                  deposit ? '+' : '-',
                ),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: amountColor,
                  height: 1.25,
                  decoration: ok ? null : TextDecoration.lineThrough,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (balanceAfter != null && ok) ...[
                    Text(
                      'wallet_balance_after'.tr(args: [_plain(balanceAfter!)]),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: deposit
                            ? _ink.withValues(alpha: 0.6)
                            : _brown.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    time,
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: deposit && ok
                          ? _ink.withValues(alpha: 0.6)
                          : _brown.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyStatement extends StatelessWidget {
  const _EmptyStatement();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 60),
      child: Column(
        children: [
          const Text('💬', style: TextStyle(fontSize: 52))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -3, end: 3, duration: 1200.ms),
          const SizedBox(height: 12),
          Text(
            'no_transactions'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'transactions_empty_desc'.tr(),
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
