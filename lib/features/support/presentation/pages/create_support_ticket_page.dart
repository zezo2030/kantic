import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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

// Writing paper: warm white sheet, faint ruled lines, red margin.
const _paper = Color(0xFFFFFDF8);
const _rule = Color(0xFFF1DCC4);

/// Line height used both by the text and the ruled lines under it.
const _lineHeight = 30.0;
const _textSize = 15.0;

String _categoryEmoji(TicketCategory c) => switch (c) {
  TicketCategory.booking => '🎟️',
  TicketCategory.payment => '💳',
  TicketCategory.technical => '🛠️',
  TicketCategory.complaint => '😟',
  TicketCategory.suggestion => '💡',
  TicketCategory.other => '💬',
};

/// Wax-seal colors from calm to urgent.
List<Color> _sealColors(TicketPriority p) => switch (p) {
  TicketPriority.low => [const Color(0xFF6BD49A), _green],
  TicketPriority.medium => [const Color(0xFFFFE08A), _sun],
  TicketPriority.high => [const Color(0xFFFFB25C), _ember.first],
  TicketPriority.urgent => [const Color(0xFFFF6B5C), _ember.last],
};

class CreateSupportTicketPage extends StatefulWidget {
  const CreateSupportTicketPage({super.key});

  @override
  State<CreateSupportTicketPage> createState() =>
      _CreateSupportTicketPageState();
}

class _CreateSupportTicketPageState extends State<CreateSupportTicketPage> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();
  TicketCategory _category = TicketCategory.other;
  TicketPriority _priority = TicketPriority.medium;

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final cubit = context.read<SupportCubit>();
    final ticket = await cubit.createTicket(
      subject: _subjectController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _category,
      priority: _priority,
    );
    if (!mounted) return;
    if (ticket != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('support_created_success'.tr()),
          backgroundColor: _green,
        ),
      );
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('support_created_error'.tr()),
          backgroundColor: _ember.last,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: BlocBuilder<SupportCubit, SupportState>(
          builder: (context, state) {
            final submitting = state is SupportCreating;
            return SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  children: [
                    const _TopBar(),
                    // The letter sheet.
                    _LetterSheet(
                      children: [
                        Text(
                          'support_letter_greeting'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'support_create_intro'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _brown,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _SectionLabel(text: 'support_subject'.tr()),
                        TextFormField(
                          controller: _subjectController,
                          maxLength: 120,
                          style: _writing,
                          decoration: _lineDecoration(
                            hint: 'support_subject_hint'.tr(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'support_validation_required'.tr();
                            }
                            if (v.trim().length < 3) {
                              return 'support_validation_short'.tr();
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        _SectionLabel(text: 'support_description'.tr()),
                        const SizedBox(height: 4),
                        _RuledField(
                          child: TextFormField(
                            controller: _descriptionController,
                            maxLines: 6,
                            minLines: 4,
                            maxLength: 1000,
                            style: _writing.copyWith(
                              height: _lineHeight / _textSize,
                            ),
                            decoration: _lineDecoration(
                              hint: 'support_description_hint'.tr(),
                              ruled: true,
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'support_validation_required'.tr();
                              }
                              if (v.trim().length < 10) {
                                return 'support_validation_description_short'
                                    .tr();
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.04),
                    const SizedBox(height: 22),
                    _SectionLabel(text: 'support_category'.tr()),
                    const SizedBox(height: 10),
                    _CategorySelector(
                      value: _category,
                      onChanged: (c) => setState(() => _category = c),
                    ),
                    const SizedBox(height: 22),
                    _SectionLabel(text: 'support_priority'.tr()),
                    const SizedBox(height: 10),
                    _PrioritySelector(
                      value: _priority,
                      onChanged: (p) => setState(() => _priority = p),
                    ),
                    const SizedBox(height: 28),
                    _EnvelopeButton(
                      submitting: submitting,
                      onTap: submitting ? null : _submit,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static const _writing = TextStyle(
    fontFamily: 'MontserratArabic',
    fontSize: _textSize,
    fontWeight: FontWeight.w700,
    color: _ink,
  );

  /// Fields write straight onto the paper: no box, just the ruled line.
  InputDecoration _lineDecoration({required String hint, bool ruled = false}) {
    const line = UnderlineInputBorder(
      borderSide: BorderSide(color: _rule, width: 1.5),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: _textSize,
        fontWeight: FontWeight.w600,
        color: _brown.withValues(alpha: 0.55),
        height: ruled ? _lineHeight / _textSize : null,
      ),
      counterText: '',
      isDense: true,
      contentPadding: EdgeInsets.fromLTRB(0, ruled ? 0 : 8, 0, ruled ? 0 : 8),
      errorStyle: TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: _ember.last,
      ),
      // The ruled area draws its own lines, so it has no underline.
      border: ruled ? InputBorder.none : line,
      enabledBorder: ruled ? InputBorder.none : line,
      focusedBorder: ruled
          ? InputBorder.none
          : UnderlineInputBorder(
              borderSide: BorderSide(color: _ember.first, width: 2),
            ),
      errorBorder: ruled
          ? InputBorder.none
          : UnderlineInputBorder(
              borderSide: BorderSide(color: _ember.last, width: 1.5),
            ),
      focusedErrorBorder: ruled
          ? InputBorder.none
          : UnderlineInputBorder(
              borderSide: BorderSide(color: _ember.last, width: 2),
            ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 16),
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
              'support_new_ticket'.tr(),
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
          const Text('🖋️', style: TextStyle(fontSize: 28))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.06, end: 0.04, duration: 900.ms),
        ],
      ),
    );
  }
}

/// A sheet of writing paper with a margin line and a folded corner.
class _LetterSheet extends StatelessWidget {
  const _LetterSheet({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(8),
          topEnd: Radius.circular(26),
          bottomStart: Radius.circular(8),
          bottomEnd: Radius.circular(8),
        ),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Red margin rule on the start side.
          PositionedDirectional(
            start: 30,
            top: 0,
            bottom: 0,
            child: Container(
              width: 1.5,
              color: _ember.last.withValues(alpha: 0.25),
            ),
          ),
          // Folded top-end corner.
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: _peach,
                borderRadius: BorderRadiusDirectional.only(
                  topEnd: Radius.circular(26),
                  bottomStart: Radius.circular(8),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(44, 22, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints writing lines under the description so text sits on them.
class _RuledField extends StatelessWidget {
  const _RuledField({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _RulePainter(), child: child);
  }
}

class _RulePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _rule
      ..strokeWidth = 1.5;
    // Lines only under the text rows, never under the error line.
    for (var y = _lineHeight - 3; y < size.height - 6; y += _lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) => false;
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 13,
        fontWeight: FontWeight.w900,
        color: _brown,
      ),
    );
  }
}

/// Categories as postage stamps; the chosen stamp gets an ember frame.
class _CategorySelector extends StatelessWidget {
  const _CategorySelector({required this.value, required this.onChanged});

  final TicketCategory value;
  final ValueChanged<TicketCategory> onChanged;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.95,
      children: TicketCategory.values.map((c) {
        final selected = c == value;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(c);
          },
          child: AnimatedRotation(
            turns: selected ? -0.012 : 0,
            duration: const Duration(milliseconds: 200),
            child: AnimatedScale(
              scale: selected ? 1.04 : 1,
              duration: const Duration(milliseconds: 200),
              child: CustomPaint(
                painter: _StampPainter(color: selected ? _ember.first : _peach),
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected
                          ? _ember.first.withValues(alpha: 0.1)
                          : _cream,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _categoryEmoji(c),
                          style: const TextStyle(fontSize: 26),
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            ticketCategoryLabel(c),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: selected ? _ember.last : _ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// White stamp body with scalloped (perforated) edges.
class _StampPainter extends CustomPainter {
  _StampPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 4.0;
    final body = Path()..addRect(Offset.zero & size);
    final bites = Path();
    for (var x = r * 2; x < size.width - r; x += r * 3) {
      bites
        ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: r))
        ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: r));
    }
    for (var y = r * 2; y < size.height - r; y += r * 3) {
      bites
        ..addOval(Rect.fromCircle(center: Offset(0, y), radius: r))
        ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: r));
    }
    final stamp = Path.combine(PathOperation.difference, body, bites);
    canvas.drawShadow(stamp, _brown.withValues(alpha: 0.4), 3, false);
    canvas.drawPath(stamp, Paint()..color = Colors.white);
    canvas.drawPath(
      stamp,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.color != color;
}

/// Priorities as wax seals; the chosen seal is pressed and labelled.
class _PrioritySelector extends StatelessWidget {
  const _PrioritySelector({required this.value, required this.onChanged});

  final TicketPriority value;
  final ValueChanged<TicketPriority> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: TicketPriority.values.map((p) {
        final selected = p == value;
        final colors = _sealColors(p);
        return Expanded(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(p);
            },
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  width: selected ? 58 : 46,
                  height: selected ? 58 : 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.35),
                      colors: selected
                          ? colors
                          : [
                              Colors.white,
                              Color.lerp(colors.first, Colors.white, 0.55)!,
                            ],
                    ),
                    border: Border.all(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.7)
                          : colors.last.withValues(alpha: 0.5),
                      width: selected ? 3 : 1.5,
                    ),
                    boxShadow: [
                      if (selected)
                        BoxShadow(
                          color: colors.last.withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                    ],
                  ),
                  child: Text(
                    p == TicketPriority.urgent ? '🔥' : '✦',
                    style: TextStyle(
                      fontSize: selected ? 22 : 16,
                      color: selected ? Colors.white : colors.last,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ticketPriorityLabel(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    color: selected ? _ink : _brown,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Send button drawn as a sealed envelope with an ember flap.
class _EnvelopeButton extends StatelessWidget {
  const _EnvelopeButton({required this.submitting, required this.onTap});

  final bool submitting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              onTap!();
            },
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              // Envelope flap: a soft V from the top corners.
              Positioned.fill(child: CustomPaint(painter: _FlapPainter())),
              Center(
                child: submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('✉️', style: TextStyle(fontSize: 22))
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .moveY(begin: -2, end: 2, duration: 700.ms),
                          const SizedBox(width: 10),
                          Text(
                            'support_submit'.tr(),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _FlapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height * 0.55)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      flap,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height * 0.55)
        ..lineTo(size.width, 0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => false;
}
