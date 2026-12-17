import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/widgets/playful_backdrop.dart';
import '../../data/models/support_ticket_model.dart';
import '../cubit/support_cubit.dart';
import '../cubit/support_state.dart';
import '../widgets/support_helpers.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Status light color, matching the tickets inbox.
Color _light(TicketStatus s) => switch (s) {
  TicketStatus.open => _sun,
  TicketStatus.inProgress => _ember.first,
  TicketStatus.waitingForCustomer => _ember.last,
  TicketStatus.resolved => _green,
  TicketStatus.closed => const Color(0xFFB9A58F),
};

String _categoryEmoji(TicketCategory c) => switch (c) {
  TicketCategory.booking => '🎟️',
  TicketCategory.payment => '💳',
  TicketCategory.technical => '🛠️',
  TicketCategory.complaint => '😟',
  TicketCategory.suggestion => '💡',
  TicketCategory.other => '💬',
};

class SupportDetailPage extends StatefulWidget {
  const SupportDetailPage({super.key, required this.ticketId});

  final String ticketId;

  @override
  State<SupportDetailPage> createState() => _SupportDetailPageState();
}

class _SupportDetailPageState extends State<SupportDetailPage> {
  late final SupportCubit _cubit;
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _cubit = GetIt.instance<SupportCubit>();
    _cubit.loadTicketDetail(widget.ticketId);
  }

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;
    final ok = await _cubit.reply(widget.ticketId, text);
    if (!mounted) return;
    if (ok) {
      _replyController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('support_reply_error'.tr()),
          backgroundColor: _ember.last,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _cream,
          body: SafeArea(
            bottom: false,
            child: BlocBuilder<SupportCubit, SupportState>(
              builder: (context, state) {
                final ticket = state is SupportDetailLoaded
                    ? state.ticket
                    : null;
                return Column(
                  children: [
                    _ChatHeader(ticket: ticket),
                    Expanded(child: _body(state)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(SupportState state) {
    if (state is SupportDetailLoading || state is SupportInitial) {
      return Center(child: CircularProgressIndicator(color: _ember.last));
    }
    if (state is SupportDetailError) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🔌', style: TextStyle(fontSize: 64))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .rotate(begin: -0.05, end: 0.05, duration: 800.ms),
              const SizedBox(height: 14),
              Text(
                state.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _cubit.loadTicketDetail(widget.ticketId);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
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
              ),
            ],
          ),
        ),
      );
    }
    if (state is SupportDetailLoaded) {
      return _DetailBody(
        ticket: state.ticket,
        isReplying: state.isReplying,
        controller: _replyController,
        scrollController: _scrollController,
        onSend: _send,
      );
    }
    return const SizedBox.shrink();
  }
}

/// Chat-app header: back, support avatar, ticket subject and status light.
class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.ticket});

  final SupportTicketModel? ticket;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: _cream,
        border: Border(
          bottom: BorderSide(color: _peach.withValues(alpha: 0.9), width: 1.5),
        ),
      ),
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
          const SizedBox(width: 12),
          _Avatar(
            emoji: t == null ? '🎧' : _categoryEmoji(t.category),
            size: 44,
            light: t == null ? null : _light(t.status),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t?.subject ?? 'support_ticket_details'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                Text(
                  t == null
                      ? 'support_sender_staff'.tr()
                      : ticketStatusLabel(t.status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: t == null
                        ? _brown
                        : Color.lerp(_light(t.status), _ink, 0.25),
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

class _Avatar extends StatelessWidget {
  const _Avatar({required this.emoji, this.size = 34, this.light});

  final String emoji;
  final double size;
  final Color? light;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Text(emoji, style: TextStyle(fontSize: size * 0.45)),
          ),
          if (light != null)
            PositionedDirectional(
              bottom: -1,
              end: -1,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: light,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: light!.withValues(alpha: 0.6),
                      blurRadius: 6,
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

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.ticket,
    required this.isReplying,
    required this.controller,
    required this.scrollController,
    required this.onSend,
  });

  final SupportTicketModel ticket;
  final bool isReplying;
  final TextEditingController controller;
  final ScrollController scrollController;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final closed = ticket.isClosed;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            children: [
              _TicketHeader(ticket: ticket),
              const SizedBox(height: 16),
              // The ticket's own description opens the thread as the
              // user's first message.
              _MessageBubble(
                text: ticket.description,
                time: ticket.createdAt,
                isMine: true,
                caption: 'support_original_description'.tr(),
              ),
              if (ticket.messages.isNotEmpty) ...[
                _DayChip(label: 'support_conversation'.tr()),
                ...ticket.messages.map(
                  (m) => _MessageBubble(
                    text: m.message,
                    time: m.timestamp,
                    isMine: m.isFromUser,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (closed)
          SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: Row(
                children: [
                  const Text('🔒', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'support_ticket_closed_notice'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _brown,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          _ReplyBar(
            controller: controller,
            isReplying: isReplying,
            onSend: onSend,
          ),
      ],
    );
  }
}

/// Centered "system message" card with the ticket facts.
class _TicketHeader extends StatelessWidget {
  const _TicketHeader({required this.ticket});
  final SupportTicketModel ticket;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: _sun.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _sun.withValues(alpha: 0.45)),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            _MetaPill(
              icon: Iconsax.tag,
              label: ticketCategoryLabel(ticket.category),
            ),
            _MetaPill(
              icon: Iconsax.flag,
              label: ticketPriorityLabel(ticket.priority),
            ),
            _MetaPill(
              icon: Iconsax.calendar_1,
              label: formatTicketDate(ticket.createdAt),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: _brown),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(child: Container(height: 1.5, color: _peach)),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: _brown,
              ),
            ),
          ),
          Expanded(child: Container(height: 1.5, color: _peach)),
        ],
      ),
    );
  }
}

/// User bubbles are ember and sit on the end side; support bubbles are
/// white with a headset avatar on the start side.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.text,
    required this.time,
    required this.isMine,
    this.caption,
  });

  final String text;
  final DateTime time;
  final bool isMine;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.sizeOf(context).width * 0.74;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: maxW),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        gradient: isMine
            ? const LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: _ember,
              )
            : null,
        color: isMine ? null : Colors.white,
        borderRadius: BorderRadiusDirectional.only(
          topStart: const Radius.circular(20),
          topEnd: const Radius.circular(20),
          bottomStart: Radius.circular(isMine ? 20 : 6),
          bottomEnd: Radius.circular(isMine ? 6 : 20),
        ),
        border: isMine ? null : Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: isMine
                ? _ember.last.withValues(alpha: 0.2)
                : _brown.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (caption != null) ...[
            Text(
              '📝 ${caption!}',
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (!isMine) ...[
            Text(
              'support_sender_staff'.tr(),
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: _ember.last,
              ),
            ),
            const SizedBox(height: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isMine ? Colors.white : _ink,
              height: 1.5,
            ),
          ),
        ],
      ),
    );

    final stamp = Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        formatTicketDate(time),
        style: TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: _brown.withValues(alpha: 0.8),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 18),
              child: _Avatar(emoji: '🎧'),
            ),
            const SizedBox(width: 8),
          ],
          Column(
            crossAxisAlignment: isMine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [bubble, stamp],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.15, end: 0);
  }
}

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({
    required this.controller,
    required this.isReplying,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isReplying;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _peach, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _brown.withValues(alpha: 0.1),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                enabled: !isReplying,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
                decoration: InputDecoration(
                  hintText: 'support_reply_hint'.tr(),
                  hintStyle: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _brown.withValues(alpha: 0.7),
                  ),
                  filled: true,
                  fillColor: _cream,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: isReplying
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      onSend();
                    },
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: isReplying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Iconsax.send_1, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
