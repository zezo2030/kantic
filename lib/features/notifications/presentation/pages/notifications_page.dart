import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/notifications_cubit.dart';
import '../../data/models/notification_model.dart';
import '../../services/notification_router.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);

// Cork board tones: light and warm, never dark.
const _cork = Color(0xFFEBCFA8);
const _corkDot = Color(0xFFD4AE80);
const _frame = Color(0xFFC99A68);

/// Paper colors for the pinned notes; picked per notification id.
const _papers = [
  Color(0xFFFFF4C2),
  Color(0xFFFFFFFF),
  Color(0xFFFFE3C7),
  Color(0xFFFFE4EA),
  Color(0xFFE4F5E8),
];

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationsCubit>().loadNotifications();
    });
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
              // The whole list hangs on one framed cork board.
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    color: _cork,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: _frame, width: 6),
                    boxShadow: [
                      BoxShadow(
                        color: _brown.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(painter: _CorkPainter()),
                        ),
                        BlocBuilder<NotificationsCubit, NotificationsState>(
                          builder: (context, state) {
                            if (state is NotificationsLoading) {
                              return Center(
                                child: CircularProgressIndicator(
                                  color: _ember.last,
                                ),
                              );
                            }

                            if (state is NotificationsError) {
                              return _PinnedMessage(
                                emoji: '😕',
                                title: state.message,
                                action: _RetryButton(
                                  onTap: () => context
                                      .read<NotificationsCubit>()
                                      .loadNotifications(),
                                ),
                              );
                            }

                            if (state is NotificationsLoaded) {
                              if (state.notifications.isEmpty) {
                                return _buildEmptyState(context);
                              }

                              return RefreshIndicator(
                                color: _ember.last,
                                onRefresh: () async {
                                  await context
                                      .read<NotificationsCubit>()
                                      .loadNotifications();
                                },
                                child: ListView.separated(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    22,
                                    16,
                                    28,
                                  ),
                                  itemCount: state.notifications.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(height: 22),
                                  itemBuilder: (context, index) {
                                    final notification =
                                        state.notifications[index];
                                    return _NotificationCard(
                                          notification: notification,
                                          onTap: () {
                                            context
                                                .read<NotificationsCubit>()
                                                .markAsRead(notification.id);
                                            _handleNotificationTap(
                                              context,
                                              notification,
                                            );
                                          },
                                          onDismiss: () {
                                            context
                                                .read<NotificationsCubit>()
                                                .deleteNotification(
                                                  notification.id,
                                                );
                                          },
                                        )
                                        .animate(
                                          delay: (50 * math.min(index, 8)).ms,
                                        )
                                        .fadeIn(duration: 280.ms)
                                        .slideY(begin: -0.08, end: 0);
                                  },
                                ),
                              );
                            }

                            return _buildEmptyState(context);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return _PinnedMessage(
      emoji: '📭',
      title: 'no_notifications'.tr(),
      subtitle: 'no_notifications_desc'.tr(),
    );
  }

  void _handleNotificationTap(
    BuildContext context,
    NotificationModel notification,
  ) {
    // Same targets as a push tap (system tray / cold start).
    final opened = openNotificationTarget(
      Navigator.of(context),
      notification.type,
      notification.data ?? const {},
    );
    if (opened) return;

    // Show notification details as a big note taken off the board.
    showDialog(
      context: context,
      builder: (context) => _NoteDialog(notification: notification),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'notifications'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                BlocBuilder<NotificationsCubit, NotificationsState>(
                  builder: (context, state) {
                    if (state is! NotificationsLoaded ||
                        state.unreadCount == 0) {
                      return const SizedBox.shrink();
                    }
                    return Row(
                      children: [
                        const _Pin(active: true, size: 10),
                        const SizedBox(width: 6),
                        Text(
                          'notifications_new_count'.tr(
                            args: ['${state.unreadCount}'],
                          ),
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _ember.last,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          BlocBuilder<NotificationsCubit, NotificationsState>(
            builder: (context, state) {
              if (state is NotificationsLoaded &&
                  state.notifications.isNotEmpty) {
                return Tooltip(
                  message: 'mark_all_read'.tr(),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      context.read<NotificationsCubit>().markAllAsRead();
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _peach, width: 1.5),
                      ),
                      child: Icon(
                        Icons.done_all_rounded,
                        color: _ember.last,
                        size: 20,
                      ),
                    ),
                  ),
                );
              }
              return const Text('📌', style: TextStyle(fontSize: 28))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .rotate(begin: -0.04, end: 0.04, duration: 1100.ms);
            },
          ),
        ],
      ),
    );
  }
}

/// Faint cork grain: seeded dots so the texture never shifts.
class _CorkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    final paint = Paint()..color = _corkDot.withValues(alpha: 0.55);
    final count = (size.width * size.height / 900).round();
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        0.8 + r.nextDouble() * 1.6,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CorkPainter old) => false;
}

/// Round push pin. Ember when the note is unread, dull when read.
class _Pin extends StatelessWidget {
  const _Pin({required this.active, this.size = 20});

  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = active
        ? const [Color(0xFFFFB25C), Color(0xFFE10000)]
        : const [Color(0xFFD9CBBB), Color(0xFFA48B72)];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: (active ? _ember.last : _brown).withValues(alpha: 0.35),
            blurRadius: size * 0.4,
            offset: Offset(0, size * 0.2),
          ),
        ],
      ),
      alignment: const Alignment(-0.35, -0.4),
      child: Container(
        width: size * 0.28,
        height: size * 0.28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.8),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _NotificationCard({
    required this.notification,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final seed = notification.id.hashCode.abs();
    final paper = _papers[seed % _papers.length];
    // A slight tilt so the board looks hand-pinned.
    final tilt = ((seed % 5) - 2) * 0.007;
    final unread = !notification.isRead;

    final note = Transform.rotate(
      angle: tilt,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
              decoration: BoxDecoration(
                color: unread ? paper : Color.lerp(paper, _cream, 0.5),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: _brown.withValues(alpha: unread ? 0.28 : 0.16),
                    blurRadius: unread ? 12 : 6,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                      border: Border.all(color: _peach, width: 1.5),
                    ),
                    child: Text(
                      _emojiFor(notification.type),
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 15,
                            fontWeight: unread
                                ? FontWeight.w900
                                : FontWeight.w700,
                            color: unread ? _ink : _ink.withValues(alpha: 0.7),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          notification.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _brown,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text('🕒', style: TextStyle(fontSize: 11)),
                            const SizedBox(width: 4),
                            Text(
                              _formatTime(notification.timestamp),
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _brown.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The pin sits on the note's top edge.
          Positioned(
            top: -9,
            left: 0,
            right: 0,
            child: Center(
              child: unread
                  ? const _Pin(active: true)
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scale(
                          begin: const Offset(0.92, 0.92),
                          end: const Offset(1.08, 1.08),
                          duration: 900.ms,
                        )
                  : const _Pin(active: false),
            ),
          ),
        ],
      ),
    );

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismiss(),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 22),
        decoration: BoxDecoration(
          color: _ember.last.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text('🗑️', style: TextStyle(fontSize: 24)),
      ),
      child: note,
    );
  }

  String _emojiFor(String type) {
    switch (type) {
      case 'booking':
      case 'BOOKING_CONFIRMED':
      case 'BOOKING_REMINDER':
      case 'BOOKING_END':
      case 'BOOKING_CANCELLED':
      case 'TICKETS_ISSUED':
      case 'RATING_REQUEST':
        return '🎟️';
      case 'offer':
      case 'PROMO':
        return '🏷️';
      case 'trip':
      case 'TRIP_STATUS':
        return '🚌';
      case 'PAYMENT_SUCCESS':
      case 'WALLET_RECHARGED':
      case 'WALLET_REWARD_CREDITED':
        return '💰';
      case 'EXPIRY_REMINDER':
        return '⏳';
      case 'EVENT_STATUS':
        return '📅';
      case 'GIFT_INVITE':
      case 'GIFT_CLAIMED':
      case 'GIFT_EXPIRED':
        return '🎁';
      default:
        return '🔔';
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inMinutes < 60) {
      return 'minutes_ago'.tr(namedArgs: {'n': '${difference.inMinutes}'});
    } else if (difference.inHours < 24) {
      return 'hours_ago'.tr(namedArgs: {'n': '${difference.inHours}'});
    } else if (difference.inDays < 7) {
      return 'days_ago'.tr(namedArgs: {'n': '${difference.inDays}'});
    } else {
      // Western digits regardless of locale.
      String two(int v) => v.toString().padLeft(2, '0');
      return '\u2066${two(time.day)}/${two(time.month)}/${time.year}\u2069';
    }
  }
}

/// A single note pinned in the middle of the board (empty and error states).
class _PinnedMessage extends StatelessWidget {
  const _PinnedMessage({
    required this.emoji,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String emoji;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Transform.rotate(
          angle: -0.03,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 22),
                decoration: BoxDecoration(
                  color: _papers.first,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(6),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _brown.withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 62))
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: -4, end: 4, duration: 1100.ms),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                        height: 1.4,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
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
                    if (action != null) ...[
                      const SizedBox(height: 18),
                      action!,
                    ],
                  ],
                ),
              ),
              const Positioned(
                top: -10,
                left: 0,
                right: 0,
                child: Center(child: _Pin(active: true, size: 24)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              'retry'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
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

/// Notification details shown as a large note with the close action.
class _NoteDialog extends StatelessWidget {
  const _NoteDialog({required this.notification});

  final NotificationModel notification;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 18),
            decoration: BoxDecoration(
              color: _papers.first,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
                topRight: Radius.circular(8),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: _brown.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  notification.title,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      notification.body,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                        height: 1.6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: _ember),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'close'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            top: -11,
            left: 0,
            right: 0,
            child: Center(child: _Pin(active: true, size: 24)),
          ),
        ],
      ),
    ).animate().scale(
      begin: const Offset(0.9, 0.9),
      end: const Offset(1, 1),
      duration: 220.ms,
      curve: Curves.easeOutBack,
    );
  }
}
