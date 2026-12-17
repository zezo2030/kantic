import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/gift_order_models.dart';
import '../cubit/my_gifts_cubit.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class MyGiftsPage extends StatelessWidget {
  const MyGiftsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GetIt.instance<MyGiftsCubit>()..loadAll(),
      child: const _MyGiftsView(),
    );
  }
}

class _MyGiftsView extends StatefulWidget {
  const _MyGiftsView();

  @override
  State<_MyGiftsView> createState() => _MyGiftsViewState();
}

class _MyGiftsViewState extends State<_MyGiftsView> {
  /// null until the user switches; opens on "received" when a gift waits.
  bool? _showReceived;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MyGiftsCubit, MyGiftsState>(
      listener: (context, state) {
        if (state is MyGiftsError) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message)));
        } else if (state is MyGiftsActionSuccess) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message.tr())));
          final claim = state.claimResult;
          if (claim != null && claim.finalAssetId != null) {
            if (claim.finalAssetType == 'offer_booking') {
              Navigator.pushNamed(
                context,
                AppRoutes.offerBookingDetails,
                arguments: {'bookingId': claim.finalAssetId},
              );
            } else if (claim.finalAssetType == 'subscription_purchase') {
              Navigator.pushNamed(
                context,
                AppRoutes.subscriptionDetails,
                arguments: {'purchaseId': claim.finalAssetId},
              );
            }
          }
        }
      },
      builder: (context, state) {
        final sentItems = switch (state) {
          MyGiftsLoaded() => state.sentItems,
          MyGiftsActionSuccess() => state.sentItems,
          _ => <GiftOrderSummaryModel>[],
        };
        final receivedItems = switch (state) {
          MyGiftsLoaded() => state.receivedItems,
          MyGiftsActionSuccess() => state.receivedItems,
          _ => <GiftOrderSummaryModel>[],
        };
        final waiting = receivedItems.where((g) => g.claimable).length;
        final showReceived = _showReceived ?? waiting > 0;
        final items = showReceived ? receivedItems : sentItems;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: _cream,
            body: RefreshIndicator(
              onRefresh: () => context.read<MyGiftsCubit>().loadAll(),
              color: _ember.last,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Header and switch share one box so the switch can
                  // overlap the header and still paint on top of it.
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _WrappedHeader(waiting: waiting),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                          child: Transform.translate(
                            offset: const Offset(0, -34),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _BoxSwitch(
                                    icon: Iconsax.send_2,
                                    label: 'sent_gifts'.tr(),
                                    count: sentItems.length,
                                    selected: !showReceived,
                                    onTap: () => _switch(false),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _BoxSwitch(
                                    icon: Iconsax.direct_inbox,
                                    label: 'received_gifts'.tr(),
                                    count: receivedItems.length,
                                    badge: waiting,
                                    selected: showReceived,
                                    onTap: () => _switch(true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state is MyGiftsLoading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (items.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyState(
                        title: showReceived
                            ? 'received_gifts_empty'.tr()
                            : 'sent_gifts_empty'.tr(),
                        subtitle: showReceived
                            ? 'received_gifts_empty_hint'.tr()
                            : 'sent_gifts_empty_hint'.tr(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) =>
                              Padding(
                                    padding: const EdgeInsets.only(bottom: 18),
                                    child: _GiftTag(
                                      key: ValueKey(
                                        '${showReceived}_${items[i].id}',
                                      ),
                                      item: items[i],
                                      received: showReceived,
                                    ),
                                  )
                                  .animate(delay: (70 * i).ms)
                                  .fadeIn(duration: 300.ms)
                                  .slideY(begin: 0.1, end: 0),
                          childCount: items.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _switch(bool received) {
    HapticFeedback.selectionClick();
    setState(() => _showReceived = received);
  }
}

/// Ember header wrapped with a ribbon cross and a bow.
class _WrappedHeader extends StatelessWidget {
  const _WrappedHeader({required this.waiting});

  final int waiting;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      height: top + 210,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _ember,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        child: Stack(
          children: [
            // Ribbon: one vertical band, one horizontal band.
            PositionedDirectional(
              end: 52,
              top: 0,
              bottom: 0,
              child: Container(width: 22, color: _sun.withValues(alpha: 0.9)),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 62,
              child: Container(height: 22, color: _sun.withValues(alpha: 0.9)),
            ),
            PositionedDirectional(
              end: 30,
              bottom: 42,
              child: const Text('🎀', style: TextStyle(fontSize: 56))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .rotate(begin: -0.04, end: 0.04, duration: 1300.ms),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, top + 10, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'my_gifts'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                  if (waiting > 0)
                    Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'gifts_waiting_count'.tr(args: ['$waiting']),
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _ember.last,
                            ),
                          ),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scale(
                          begin: const Offset(1, 1),
                          end: const Offset(1.06, 1.06),
                          duration: 900.ms,
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Big tile that switches between sent and received gifts.
class _BoxSwitch extends StatelessWidget {
  const _BoxSwitch({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final int count;
  final int badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? _ember.first : _peach,
            width: selected ? 2.5 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? _ember.first.withValues(alpha: 0.25)
                  : _brown.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(colors: _ember)
                    : null,
                color: selected ? null : _cream,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : _brown,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      color: selected ? _ink : _brown,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: selected ? _ember.last : _brown,
                    ),
                  ),
                ],
              ),
            ),
            if (badge > 0)
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _ember.last,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

(String, Color, List<Color>) _statusStyle(String status) {
  return switch (status) {
    'claimed' => (
      'gift_status_claimed'.tr(),
      const Color(0xFF16A34A),
      const [Color(0xFF4ADE80), Color(0xFF16A34A)],
    ),
    'cancelled' => (
      'gift_status_cancelled'.tr(),
      const Color(0xFFDC2626),
      const [Color(0xFFD6C3B0), Color(0xFFA48B72)],
    ),
    'expired' => (
      'gift_status_expired'.tr(),
      const Color(0xFFD97706),
      const [Color(0xFFD6C3B0), Color(0xFFA48B72)],
    ),
    _ => ('gift_status_pending_claim'.tr(), _ember.last, _ember),
  };
}

String _mapWhatsappStatus(String status) {
  switch (status) {
    case 'sent':
      return 'gift_whatsapp_status_sent'.tr();
    case 'failed':
      return 'gift_whatsapp_status_failed'.tr();
    default:
      return 'gift_whatsapp_status_pending'.tr();
  }
}

/// A gift drawn as a luggage-style tag hanging from a string.
class _GiftTag extends StatelessWidget {
  const _GiftTag({super.key, required this.item, required this.received});

  final GiftOrderSummaryModel item;
  final bool received;

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor, boxColors) = _statusStyle(item.giftStatus);
    final phone = item.recipientPhone ?? item.recipientPhoneMasked;
    final person = received ? item.senderDisplayName : phone;
    final message = (item.giftMessage ?? '').trim();
    final canResend =
        !received &&
        item.paymentStatus == 'paid' &&
        item.giftStatus == 'pending_claim';
    final claimedBy = item.claimedByDisplayName?.trim() ?? '';

    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.giftDetails,
        arguments: {'giftOrderId': item.id},
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _peach, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _brown.withValues(alpha: 0.1),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tag top: wrapped box, title, status.
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Row(
                children: [
                  _MiniBox(colors: boxColors),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.sourceProductTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Iconsax.location,
                              size: 12,
                              color: _brown,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                item.branchName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _brown,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: _MessageNote(text: message),
              ),
            // Dashed fold line.
            const _DashedDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (person != null && person.isNotEmpty)
                        Expanded(
                          child: _Person(
                            label: received
                                ? 'gift_sender_name'.tr()
                                : 'gift_recipient_phone'.tr(),
                            value: person,
                            ltr: !received,
                          ),
                        )
                      else
                        const Spacer(),
                      Text(
                        '${item.total.toStringAsFixed(item.total % 1 == 0 ? 0 : 2)} ${item.currency}',
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: _ember.last,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (!received && item.whatsappMessageStatus != null)
                        _Chip(
                          icon: Iconsax.message,
                          text: _mapWhatsappStatus(item.whatsappMessageStatus!),
                        ),
                      if (item.whatsappSentAt != null)
                        _Chip(
                          icon: Iconsax.send_1,
                          text: DateFormat(
                            'd MMM, h:mm a',
                            'en',
                          ).format(item.whatsappSentAt!.toLocal()),
                          ltr: true,
                        ),
                      if (item.claimExpiresAt != null &&
                          item.giftStatus == 'pending_claim')
                        _Chip(
                          icon: Iconsax.timer_1,
                          text:
                              '${'gift_claim_expires'.tr()} ${DateFormat('d MMM', 'en').format(item.claimExpiresAt!.toLocal())}',
                        ),
                      if (claimedBy.isNotEmpty)
                        _Chip(
                          icon: Iconsax.user_tick,
                          text: '${'gift_claimed_by'.tr()} $claimedBy',
                        ),
                    ],
                  ),
                  if (received && item.claimable) ...[
                    const SizedBox(height: 14),
                    _ActionButton(
                      filled: true,
                      icon: Iconsax.gift,
                      label: 'gift_claim_now'.tr(),
                      onTap: () =>
                          context.read<MyGiftsCubit>().claimGift(item.id),
                    ),
                  ],
                  if (canResend) ...[
                    const SizedBox(height: 14),
                    _ActionButton(
                      filled: false,
                      icon: Iconsax.refresh,
                      label: 'gift_resend_invite'.tr(),
                      onTap: () =>
                          context.read<MyGiftsCubit>().resendInvite(item.id),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small wrapped box with a ribbon cross.
class _MiniBox extends StatelessWidget {
  const _MiniBox({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: 8, color: _sun),
          Container(height: 8, color: _sun),
          const Icon(Iconsax.gift5, size: 18, color: Colors.white),
        ],
      ),
    );
  }
}

class _MessageNote extends StatelessWidget {
  const _MessageNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💌', style: TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontStyle: FontStyle.italic,
                color: _ink,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Side notches like a torn tag.
        Container(
          width: 10,
          height: 20,
          decoration: const BoxDecoration(
            color: _cream,
            borderRadius: BorderRadiusDirectional.horizontal(
              end: Radius.circular(10),
            ),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 2,
            child: CustomPaint(painter: _DashPainter()),
          ),
        ),
        Container(
          width: 10,
          height: 20,
          decoration: const BoxDecoration(
            color: _cream,
            borderRadius: BorderRadiusDirectional.horizontal(
              start: Radius.circular(10),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _peach
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    for (var x = 6.0; x < size.width - 6; x += 12) {
      canvas.drawLine(Offset(x, 1), Offset(x + 6, 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

class _Person extends StatelessWidget {
  const _Person({required this.label, required this.value, this.ltr = false});

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _sun.withValues(alpha: 0.25),
            shape: BoxShape.circle,
          ),
          child: const Icon(Iconsax.user, size: 16, color: _ink),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _brown,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr ? TextDirection.ltr : null,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, this.ltr = false});

  final IconData icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _brown),
          const SizedBox(width: 5),
          Text(
            text,
            textDirection: ltr ? TextDirection.ltr : null,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.filled,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool filled;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: _ember) : null,
          color: filled ? null : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: filled ? null : Border.all(color: _ember.first, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: filled ? Colors.white : _ember.last),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: filled ? Colors.white : _ember.last,
              ),
            ),
          ],
        ),
      ),
    );
    if (!filled) return button;
    return button
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 1800.ms, color: Colors.white.withValues(alpha: 0.4));
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🎁', style: TextStyle(fontSize: 70))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -5, end: 5, duration: 1000.ms),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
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
