// Event Request Card - Presentation Widget
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;

import '../../domain/entities/event_request_entity.dart';
import '../../domain/entities/event_request_status.dart';

const _peach = Color(0xFFFFE3C7);
const _cream = Color(0xFFFFF6EC);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];

/// Where a request is in its journey: 0 sent, 1 priced, 2 paid, 3 confirmed,
/// -1 rejected.
int eventRequestStage(EventRequestStatus s) => _EventRequestCardState.stage(s);

/// Party-invitation card: a coloured date stub, the event facts, a four-step
/// progress tracker and the quoted price.
class EventRequestCard extends StatefulWidget {
  final EventRequestEntity request;
  final VoidCallback onTap;

  const EventRequestCard({
    super.key,
    required this.request,
    required this.onTap,
  });

  @override
  State<EventRequestCard> createState() => _EventRequestCardState();
}

class _EventRequestCardState extends State<EventRequestCard> {
  bool _pressed = false;

  static String typeLabel(String type) {
    switch (type) {
      case 'birthday':
        return 'event_type_birthday'.tr();
      case 'graduation':
        return 'event_type_graduation'.tr();
      case 'family':
        return 'event_type_family'.tr();
      case 'corporate':
        return 'event_type_corporate'.tr();
      case 'wedding':
        return 'event_type_wedding'.tr();
      case 'other':
        return 'event_type_other'.tr();
      default:
        return type;
    }
  }

  static IconData typeIcon(String type) {
    switch (type) {
      case 'birthday':
        return Iconsax.cake;
      case 'graduation':
        return Iconsax.medal_star;
      case 'family':
        return Iconsax.home_2;
      case 'corporate':
        return Iconsax.briefcase;
      case 'wedding':
        return Iconsax.heart;
      default:
        return Iconsax.star;
    }
  }

  static List<Color> typeColors(String type) {
    switch (type) {
      case 'birthday':
        return const [Color(0xFFFF5CAB), Color(0xFFFF6A00)];
      case 'graduation':
        return const [Color(0xFF8B5CF6), Color(0xFF6366F1)];
      case 'family':
        return const [Color(0xFF14B8A6), Color(0xFF0EA5E9)];
      case 'corporate':
        return const [Color(0xFF4C83FF), Color(0xFF7C4DFF)];
      case 'wedding':
        return const [Color(0xFFEC4899), Color(0xFFF43F5E)];
      default:
        return _ember;
    }
  }

  /// 0 sent, 1 priced, 2 paid, 3 confirmed; -1 when rejected.
  static int stage(EventRequestStatus s) {
    switch (s) {
      case EventRequestStatus.draft:
      case EventRequestStatus.submitted:
      case EventRequestStatus.underReview:
        return 0;
      case EventRequestStatus.quoted:
      case EventRequestStatus.invoiced:
        return 1;
      case EventRequestStatus.depositPaid:
      case EventRequestStatus.paid:
        return 2;
      case EventRequestStatus.confirmed:
        return 3;
      case EventRequestStatus.rejected:
        return -1;
    }
  }

  static ({String label, Color color}) statusStyle(EventRequestStatus s) {
    switch (s) {
      case EventRequestStatus.draft:
        return (label: 'draft'.tr(), color: const Color(0xFF8A6A4A));
      case EventRequestStatus.submitted:
        return (label: 'submitted'.tr(), color: const Color(0xFF4F46E5));
      case EventRequestStatus.underReview:
        return (label: 'under_review'.tr(), color: const Color(0xFFCA8A04));
      case EventRequestStatus.quoted:
        return (label: 'quoted'.tr(), color: const Color(0xFF9333EA));
      case EventRequestStatus.invoiced:
        return (label: 'invoiced'.tr(), color: const Color(0xFF0891B2));
      case EventRequestStatus.depositPaid:
        return (
          label: 'status_deposit_paid'.tr(),
          color: const Color(0xFFEA580C),
        );
      case EventRequestStatus.paid:
        return (label: 'paid'.tr(), color: const Color(0xFF16A34A));
      case EventRequestStatus.confirmed:
        return (label: 'confirmed'.tr(), color: const Color(0xFF16A34A));
      case EventRequestStatus.rejected:
        return (label: 'rejected'.tr(), color: const Color(0xFFE11D48));
    }
  }

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final colors = typeColors(r.type);
    final start = r.startTime.toLocal();
    final status = statusStyle(r.status);
    final price = r.quotedPrice ?? r.totalPrice;

    return GestureDetector(
      onTapDown: (_) {
        _set(true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: colors.first.withValues(alpha: 0.18),
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: _DateStub.width,
                child: _DateStub(
                  date: start,
                  colors: colors,
                  icon: typeIcon(r.type),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  _DateStub.width + 14,
                  14,
                  14,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            typeLabel(r.type),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _StatusChip(label: status.label, color: status.color),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Fact(
                          icon: Iconsax.clock,
                          text: DateFormat('h:mm a', 'en').format(start),
                          ltr: true,
                        ),
                        _Fact(
                          icon: Iconsax.timer_1,
                          text: 'duration_hours_value'.tr(
                            args: [r.durationHours.toString()],
                          ),
                        ),
                        _Fact(
                          icon: Iconsax.people,
                          text: 'persons_count_value'.tr(
                            args: [r.persons.toString()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _StageTracker(stage: stage(r.status), color: colors.first),
                    const SizedBox(height: 12),
                    _DashedLine(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _brown.withValues(alpha: 0.7),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const Spacer(),
                        if (price != null) ...[
                          Text(
                            price.toStringAsFixed(0),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: _ember.last,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'currency'.tr(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _brown,
                            ),
                          ),
                        ] else
                          Text(
                            'quoted_price'.tr(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _brown.withValues(alpha: 0.6),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: colors),
                            shape: BoxShape.circle,
                          ),
                          // Material arrows mirror themselves in RTL.
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: Colors.white,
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
    );
  }
}

/// Coloured tear-off stub with the event day, month and weekday.
class _DateStub extends StatelessWidget {
  const _DateStub({
    required this.date,
    required this.colors,
    required this.icon,
  });

  final DateTime date;
  final List<Color> colors;
  final IconData icon;

  static const double width = 82;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          // Perforation dots along the inner edge.
          PositionedDirectional(
            end: -4,
            top: 0,
            bottom: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < 7; i++)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${date.day}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('MMM', 'en').format(date).toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                      color: Colors.white.withValues(alpha: 0.95),
                    ),
                  ),
                  Text(
                    '${date.year}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.8),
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, this.ltr = false});

  final IconData icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _brown),
          const SizedBox(width: 4),
          Text(
            text,
            textDirection: ltr ? TextDirection.ltr : null,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Four dots joined by a line: sent → priced → paid → confirmed.
class _StageTracker extends StatelessWidget {
  const _StageTracker({required this.stage, required this.color});

  final int stage;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (stage < 0) {
      return Row(
        children: [
          const Icon(Iconsax.close_circle, size: 15, color: Color(0xFFE11D48)),
          const SizedBox(width: 5),
          Text(
            'rejected'.tr(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFFE11D48),
            ),
          ),
        ],
      );
    }
    final labels = [
      'submitted'.tr(),
      'quoted'.tr(),
      'paid'.tr(),
      'confirmed'.tr(),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: i <= stage ? color : _peach,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              Container(
                width: i == stage ? 16 : 11,
                height: i == stage ? 16 : 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= stage ? color : Colors.white,
                  border: Border.all(
                    color: i <= stage ? color : _peach,
                    width: i == stage ? 3.5 : 2,
                  ),
                  boxShadow: i == stage
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
                child: i < stage
                    ? const Icon(Icons.check, size: 7, color: Colors.white)
                    : null,
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Text(
                  labels[i],
                  textAlign: i == 0
                      ? TextAlign.start
                      : i == 3
                      ? TextAlign.end
                      : TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: i == stage ? FontWeight.w900 : FontWeight.w700,
                    color: i <= stage ? _ink : _brown.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DashedLine extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size(double.infinity, 1.5),
      painter: _DashPainter(),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _peach
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}
