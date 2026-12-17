import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';
import '../../../../core/utils/user_error_message.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../data/models/gift_order_models.dart';
import '../../domain/repositories/gift_orders_repository.dart';
import '../../services/gift_link_service.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Left-to-right isolate around times inside Arabic lines.
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);

TextStyle _font(double size, FontWeight weight, Color color, {double? h}) =>
    TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: h,
    );

class GiftClaimPreviewPage extends StatefulWidget {
  const GiftClaimPreviewPage({super.key, required this.token});

  final String token;

  @override
  State<GiftClaimPreviewPage> createState() => _GiftClaimPreviewPageState();
}

class _GiftClaimPreviewPageState extends State<GiftClaimPreviewPage> {
  late final GiftOrdersRepository _repository;
  late final GiftLinkService _giftLinkService;
  late Future<GiftClaimPreviewModel> _future;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    _repository = GetIt.instance<GiftOrdersRepository>();
    _giftLinkService = GetIt.instance<GiftLinkService>();
    _future = _repository.resolveClaimToken(widget.token);
  }

  Future<void> _reload() async {
    setState(() {
      _future = _repository.resolveClaimToken(widget.token);
    });
  }

  Future<void> _claimGift(GiftClaimPreviewModel preview) async {
    if (_claiming) return;
    final authState = context.read<AuthCubit>().state;
    if (authState is! Authenticated) {
      await _giftLinkService.rememberPendingClaimToken(widget.token);
      if (!mounted) return;
      Navigator.pushNamed(context, AppRoutes.login);
      return;
    }

    setState(() => _claiming = true);
    try {
      final result = await _repository.claimGift(
        preview.giftOrderId,
        claimToken: widget.token,
      );
      await _giftLinkService.clearPendingClaimToken();
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('gift_claimed_successfully'.tr())));

      if (result.finalAssetType == 'offer_booking' &&
          result.finalAssetId != null) {
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.offerBookingDetails,
          arguments: {'bookingId': result.finalAssetId},
        );
        return;
      }

      if (result.finalAssetType == 'subscription_purchase' &&
          result.finalAssetId != null) {
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.subscriptionDetails,
          arguments: {'purchaseId': result.finalAssetId},
        );
        return;
      }

      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const _TopBar(),
              Expanded(
                child: FutureBuilder<GiftClaimPreviewModel>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const _LoadingBox();
                    }

                    if (snapshot.hasError) {
                      return _InvalidState(onRetry: _reload);
                    }

                    final preview = snapshot.data;
                    if (preview == null) {
                      return const SizedBox.shrink();
                    }

                    return _buildPreview(context, preview);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context, GiftClaimPreviewModel preview) {
    final statusTitle = switch (preview.status) {
      'claimed' => 'gift_claim_status_claimed'.tr(),
      'expired' => 'gift_claim_status_expired'.tr(),
      'cancelled' => 'gift_claim_status_cancelled'.tr(),
      _ => 'gift_claim_status_ready'.tr(),
    };

    final canClaim = preview.claimable && preview.status == 'pending_claim';
    final paid = preview.paymentStatus == 'paid';

    // What waits inside the box depends on whether it can be taken.
    final inside = !paid
        ? '⏳'
        : switch (preview.status) {
            'claimed' => '✅',
            'expired' => '⌛',
            'cancelled' => '🚫',
            _ => preview.giftType == 'subscription' ? '💎' : '🎟️',
          };

    final sender = preview.senderDisplayName?.trim() ?? '';
    final message = (preview.giftMessage ?? '').trim();

    String? expires;
    if (preview.claimExpiresAt != null) {
      final d = preview.claimExpiresAt!.toLocal();
      final lang = context.locale.languageCode;
      expires =
          '${d.day} ${DateFormat('MMMM', lang).format(d)} ${d.year}'
          ' · $_lri${DateFormat('h:mm a', 'en').format(d)}$_pdi';
    }

    return RefreshIndicator(
      onRefresh: _reload,
      color: _ember.last,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          _UnboxStage(inside: inside, celebrate: canClaim),
          _RevealCard(
            title: preview.sourceProductTitle,
            branch: preview.branchName,
            sender: sender,
            expires: expires,
            statusTitle: statusTitle,
            ready: canClaim,
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 16),
            _TuckedNote(message: message),
          ],
          const SizedBox(height: 20),
          if (!paid)
            _StateCard(emoji: '⏳', message: 'gift_claim_payment_pending'.tr())
          else if (!canClaim)
            _StateCard(emoji: inside, message: statusTitle),
          if (canClaim)
            _ClaimButton(
              busy: _claiming,
              onTap: _claiming ? null : () => _claimGift(preview),
            ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
              'gift_claim_preview_title'.tr(),
              style: _font(24, FontWeight.w900, _ink),
            ),
          ),
          const Text('✨', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(0.8, 0.8),
                end: const Offset(1.15, 1.15),
                duration: 800.ms,
              ),
        ],
      ),
    );
  }
}

/// The unboxing: a white box tied with ember ribbon; the lid lifts off and
/// floats up, sparkles burst out and the gift rises into view.
class _UnboxStage extends StatelessWidget {
  const _UnboxStage({required this.inside, required this.celebrate});

  final String inside;
  final bool celebrate;

  static const _lift = 700;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          // Warm glow that swells as the lid comes off.
          Positioned(
            bottom: 40,
            child:
                Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _sun.withValues(alpha: 0.55),
                            _sun.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    )
                    .animate(delay: _lift.ms)
                    .scale(
                      begin: const Offset(0.2, 0.2),
                      end: const Offset(1, 1),
                      duration: 600.ms,
                      curve: Curves.easeOut,
                    )
                    .fadeIn(duration: 300.ms),
          ),
          // The gift rising out.
          Positioned(
            bottom: 100,
            child: Text(inside, style: const TextStyle(fontSize: 64))
                .animate(delay: (_lift + 150).ms)
                .moveY(
                  begin: 70,
                  end: 0,
                  duration: 650.ms,
                  curve: Curves.easeOutBack,
                )
                .fadeIn(duration: 200.ms)
                .then(delay: 200.ms)
                .shake(hz: 3, rotation: 0.06, duration: 500.ms),
          ),
          // Box body (drawn after the gift so it hides the gift's start).
          Positioned(
            bottom: 0,
            child: Container(
              width: 190,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                  bottom: Radius.circular(22),
                ),
                border: Border.all(color: _peach, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: _ember.first.withValues(alpha: 0.15),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      width: 24,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: _ember,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 46,
                    height: 24,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: _ember),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Lid: sits on the box, then lifts and floats away tipped.
          Positioned(
            bottom: 112,
            child:
                SizedBox(
                      width: 206,
                      height: 66,
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _peach, width: 2),
                            ),
                            child: Center(
                              child: Container(
                                width: 24,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(colors: _ember),
                                ),
                              ),
                            ),
                          ),
                          const Positioned(
                            top: 0,
                            child: Text('🎀', style: TextStyle(fontSize: 40)),
                          ),
                        ],
                      ),
                    )
                    .animate()
                    .shake(hz: 5, rotation: 0.03, duration: 500.ms)
                    .then(delay: 200.ms)
                    .moveY(
                      begin: 0,
                      end: -90,
                      duration: 600.ms,
                      curve: Curves.easeOutCubic,
                    )
                    .moveX(begin: 0, end: 60, duration: 600.ms)
                    .rotate(begin: 0, end: 0.06, duration: 600.ms)
                    .fade(begin: 1, end: 0.9, duration: 600.ms),
          ),
          // Sparkle burst from the mouth of the box.
          for (var i = 0; i < 7; i++) _burst(i),
        ],
      ),
    );
  }

  Widget _burst(int i) {
    const bits = ['✨', '⭐', '🎉', '✨', '💫', '⭐', '✨'];
    final angle = math.pi + (math.pi / 6) * i;
    final reach = celebrate ? 120.0 : 70.0;
    return Positioned(
      bottom: 110,
      child: Text(bits[i], style: const TextStyle(fontSize: 20))
          .animate(delay: (_lift + 60 * i).ms)
          .fadeIn(duration: 120.ms)
          .move(
            begin: Offset.zero,
            end: Offset(math.cos(angle) * reach, math.sin(angle) * reach),
            duration: 700.ms,
            curve: Curves.easeOutCubic,
          )
          .scale(
            begin: const Offset(0.4, 0.4),
            end: const Offset(1.2, 1.2),
            duration: 700.ms,
          )
          .then()
          .fadeOut(duration: 600.ms),
    );
  }
}

/// The card that rises out of the box: what the gift is, who sent it, until
/// when it can be taken and its status.
class _RevealCard extends StatelessWidget {
  const _RevealCard({
    required this.title,
    required this.branch,
    required this.sender,
    required this.expires,
    required this.statusTitle,
    required this.ready,
  });

  final String title;
  final String branch;
  final String sender;
  final String? expires;
  final String statusTitle;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final statusColor = ready ? _green : _brown;
    return Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _peach, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              if (sender.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _peach),
                  ),
                  child: Text(
                    '🙋 ${'gift_sender_name'.tr()}: $sender',
                    style: _font(12, FontWeight.w800, _brown),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ShaderMask(
                shaderCallback: (r) =>
                    const LinearGradient(colors: _ember).createShader(r),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: _font(24, FontWeight.w900, Colors.white, h: 1.3),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '📍 $branch',
                textAlign: TextAlign.center,
                style: _font(13, FontWeight.w700, _brown),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(
                    emoji: ready ? '🎉' : 'ℹ️',
                    text: statusTitle,
                    color: statusColor,
                  ),
                  if (expires != null)
                    _Pill(
                      emoji: '⏳',
                      text: '${'gift_claim_expires'.tr()}: $expires',
                      color: _ember.first,
                    ),
                ],
              ),
            ],
          ),
        )
        .animate(delay: 1300.ms)
        .fadeIn(duration: 350.ms)
        .slideY(begin: 0.25, end: 0, curve: Curves.easeOutBack);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.emoji, required this.text, required this.color});

  final String emoji;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$emoji  $text',
        textAlign: TextAlign.center,
        style: _font(12, FontWeight.w800, color, h: 1.4),
      ),
    );
  }
}

/// The gift message on a sun-yellow note tucked into the box.
class _TuckedNote extends StatelessWidget {
  const _TuckedNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
          angle: -0.02,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1C9),
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(22),
                topEnd: Radius.circular(22),
                bottomStart: Radius.circular(22),
                bottomEnd: Radius.circular(6),
              ),
              border: Border.all(
                color: _sun.withValues(alpha: 0.6),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('💌', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(
                      'gift_message_title'.tr(),
                      style: _font(14, FontWeight.w900, _ember.last),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(message, style: _font(15, FontWeight.w700, _ink, h: 1.7)),
              ],
            ),
          ),
        )
        .animate(delay: 1550.ms)
        .fadeIn(duration: 300.ms)
        .slideX(begin: 0.1, end: 0);
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.emoji, required this.message});

  final String emoji;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: _cream,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: _font(14, FontWeight.w800, _ink, h: 1.5),
            ),
          ),
        ],
      ),
    ).animate(delay: 1500.ms).fadeIn(duration: 300.ms);
  }
}

class _ClaimButton extends StatelessWidget {
  const _ClaimButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(20),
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
            if (busy)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(Iconsax.gift, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(
              busy ? 'verifying_payment'.tr() : 'gift_claim_now'.tr(),
              style: _font(16, FontWeight.w900, Colors.white),
            ),
          ],
        ),
      ),
    );
    if (busy) return button;
    return button
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          delay: 1800.ms,
          duration: 1200.ms,
          color: Colors.white.withValues(alpha: 0.35),
        );
  }
}

class _LoadingBox extends StatelessWidget {
  const _LoadingBox();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🎁', style: TextStyle(fontSize: 58))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(
                begin: 0,
                end: -12,
                duration: 500.ms,
                curve: Curves.easeOut,
              ),
          const SizedBox(height: 18),
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: _ember.last,
            ),
          ),
        ],
      ),
    );
  }
}

class _InvalidState extends StatelessWidget {
  const _InvalidState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: const Text('📦', style: TextStyle(fontSize: 44)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.03, end: 0.03, duration: 1000.ms),
            const SizedBox(height: 20),
            Text(
              'gift_claim_invalid'.tr(),
              textAlign: TextAlign.center,
              style: _font(16, FontWeight.w900, _ink, h: 1.5),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 12,
                ),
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
                      style: _font(14, FontWeight.w800, Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
