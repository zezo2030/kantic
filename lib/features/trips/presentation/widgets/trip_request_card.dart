import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../../domain/entities/school_trip_request_entity.dart';
import '../../domain/entities/trip_request_status.dart';

const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _margin = Color(0xFFFF8A80);

final _ltrStart = String.fromCharCode(0x2066);
final _ltrEnd = String.fromCharCode(0x2069);

String fmtTripMoney(double v) =>
    v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

/// "14:30:00" / "14:30" → "2:30 PM"; anything else is shown as-is.
String? formatTripTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw.trim());
  if (m == null) return raw;
  final t = DateTime(2000, 1, 1, int.parse(m[1]!), int.parse(m[2]!));
  return DateFormat('h:mm a', 'en').format(t);
}

double? tripTotal(SchoolTripRequestEntity r) => r.quotedPrice ?? r.totalPrice;

/// Amount paid so far; falls back to the status when the API omits it.
double tripPaid(SchoolTripRequestEntity r) {
  if (r.amountPaid != null) return r.amountPaid!;
  switch (r.status) {
    case TripRequestStatus.paid:
    case TripRequestStatus.completed:
      return tripTotal(r) ?? 0;
    case TripRequestStatus.depositPaid:
      return r.depositAmount ?? 0;
    default:
      return 0;
  }
}

(String, Color) tripStatusStyle(TripRequestStatus s) {
  switch (s) {
    case TripRequestStatus.pending:
      return ('status_pending'.tr(), const Color(0xFFD97706));
    case TripRequestStatus.underReview:
      return ('status_under_review'.tr(), const Color(0xFF6366F1));
    case TripRequestStatus.approved:
      return ('status_approved'.tr(), const Color(0xFF0284C7));
    case TripRequestStatus.invoiced:
      return ('status_invoiced'.tr(), const Color(0xFF0891B2));
    case TripRequestStatus.depositPaid:
      return ('status_deposit_paid'.tr(), const Color(0xFFEA580C));
    case TripRequestStatus.paid:
      return ('status_paid'.tr(), const Color(0xFF16A34A));
    case TripRequestStatus.completed:
      return ('status_completed'.tr(), const Color(0xFF7C3AED));
    case TripRequestStatus.rejected:
      return ('status_rejected'.tr(), const Color(0xFFDC2626));
    case TripRequestStatus.cancelled:
      return ('status_cancelled'.tr(), const Color(0xFFDC2626));
    case TripRequestStatus.unknown:
      return ('status_unknown'.tr(), _brown);
  }
}

/// A trip request drawn as a page torn from a school notebook,
/// with the status stamped on it.
class TripRequestCard extends StatefulWidget {
  const TripRequestCard({super.key, required this.request, this.onTap});

  final SchoolTripRequestEntity request;
  final VoidCallback? onTap;

  @override
  State<TripRequestCard> createState() => _TripRequestCardState();
}

class _TripRequestCardState extends State<TripRequestCard> {
  static const double _gutter = 44;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final (statusLabel, statusColor) = tripStatusStyle(r.status);
    final time = formatTripTime(r.preferredTime);
    final total = tripTotal(r);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: CustomPaint(
              painter: _NotebookPainter(gutter: _gutter, rtl: rtl),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      _gutter + 14,
                      16,
                      16,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 84),
                          child: Text(
                            r.schoolName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                              height: 1.3,
                            ),
                          ),
                        ),
                        Text(
                          '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _brown,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _Field(
                                label: 'preferred_date'.tr(),
                                value: DateFormat('d MMM', 'en')
                                    .format(r.preferredDate),
                              ),
                            ),
                            Expanded(
                              child: _Field(
                                label: 'participants'.tr(),
                                value:
                                    '${r.studentsCount + r.accompanyingAdults}',
                              ),
                            ),
                            if (time != null)
                              Expanded(
                                child: _Field(
                                  label: 'time'.tr(),
                                  value: time,
                                ),
                              ),
                          ],
                        ),
                        if (total != null && total > 0) ...[
                          const SizedBox(height: 14),
                          _PaidLine(paid: tripPaid(r), total: total),
                        ],
                      ],
                    ),
                  ),
                  PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: _Stamp(label: statusLabel, color: statusColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ruled lines, a red margin and binder holes.
class _NotebookPainter extends CustomPainter {
  _NotebookPainter({required this.gutter, required this.rtl});

  final double gutter;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final rule = Paint()
      ..color = const Color(0xFFFFEFE0)
      ..strokeWidth = 1;
    for (var y = 30.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    final mx = rtl ? size.width - gutter : gutter;
    canvas.drawLine(
      Offset(mx, 0),
      Offset(mx, size.height),
      Paint()
        ..color = _margin
        ..strokeWidth = 1.5,
    );
    final hx = rtl ? size.width - gutter / 2 : gutter / 2;
    final hole = Paint()..color = const Color(0xFFFFF6EC);
    final rim = Paint()
      ..color = _peach
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final count = size.height > 150 ? 3 : 2;
    for (var i = 0; i < count; i++) {
      final y = size.height * (i + 1) / (count + 1);
      canvas.drawCircle(Offset(hx, y), 7, hole);
      canvas.drawCircle(Offset(hx, y), 7, rim);
    }
  }

  @override
  bool shouldRepaint(_NotebookPainter old) =>
      old.gutter != gutter || old.rtl != rtl;
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.18,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 92),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.8), width: 2),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: color.withValues(alpha: 0.6)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: color.withValues(alpha: 0.9),
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _brown,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: _ink,
          ),
        ),
      ],
    );
  }
}

class _PaidLine extends StatelessWidget {
  const _PaidLine({required this.paid, required this.total});

  final double paid;
  final double total;

  @override
  Widget build(BuildContext context) {
    final full = paid >= total;
    final color = full ? const Color(0xFF16A34A) : const Color(0xFFEA580C);
    return Row(
      children: [
        Icon(
          full ? Icons.check_circle_rounded : Icons.payments_outlined,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'trip_paid_of'.tr(args: [
              '$_ltrStart${fmtTripMoney(paid)}$_ltrEnd',
              '$_ltrStart${fmtTripMoney(total)}$_ltrEnd ${'currency'.tr()}',
            ]),
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
