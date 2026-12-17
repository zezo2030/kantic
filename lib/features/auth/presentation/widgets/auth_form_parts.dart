import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/saudi_phone_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';

const kAuthEmber = [Color(0xFFFF8A00), Color(0xFFE10000)];
const kAuthPeach = Color(0xFFFFE3C7);
const kAuthInk = Color(0xFF2B1A0E);
const kAuthBrown = Color(0xFF8A6A4A);

const _fieldText = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  color: kAuthInk,
  fontFamily: 'MontserratArabic',
);

/// A stored E.164 number as shown to the visitor: `+966 501 234 567`.
String authPrintedPhone(String phone) {
  final national = SaudiPhoneUtils.stripToNationalDigits(
    phone,
  ).replaceAllMapped(RegExp(r'\d{3}(?=\d)'), (m) => '${m[0]} ');
  return '+${SaudiPhoneUtils.dialCodeDigits} $national';
}

InputDecoration authFieldDecoration({
  required String hint,
  required Widget prefix,
  BoxConstraints? prefixConstraints,
  Widget? suffix,
  Color fill = kPlayfulCream,
}) {
  OutlineInputBorder border(Color color, [double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: color, width: width),
      );

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: kAuthBrown.withValues(alpha: 0.55),
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      fontFamily: 'MontserratArabic',
    ),
    filled: true,
    fillColor: fill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    prefixIcon: prefix,
    prefixIconConstraints: prefixConstraints,
    suffixIcon: suffix,
    border: border(kAuthPeach),
    enabledBorder: border(kAuthPeach),
    focusedBorder: border(kAuthEmber.first, 2),
    errorBorder: border(AppColors.errorColor),
    focusedErrorBorder: border(AppColors.errorColor, 2),
  );
}

class AuthPhoneField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? nextFocus;
  final Color fill;

  const AuthPhoneField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.nextFocus,
    this.fill = kPlayfulCream,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.phone,
        textInputAction: nextFocus == null
            ? TextInputAction.done
            : TextInputAction.next,
        onFieldSubmitted: (_) => nextFocus?.requestFocus(),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: _fieldText,
        decoration: authFieldDecoration(
          hint: 'saudi_mobile_hint'.tr(),
          fill: fill,
          prefixConstraints: const BoxConstraints(minHeight: 44),
          prefix: Padding(
            padding: const EdgeInsets.only(left: 8, right: 10),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: kAuthEmber),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '+${SaudiPhoneUtils.dialCodeDigits}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    height: 1.2,
                    fontFamily: 'MontserratArabic',
                  ),
                ),
              ),
            ),
          ),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'kinetic_mobile_number_required'.tr();
          }
          final e164 = SaudiPhoneUtils.toE164(value);
          if (!SaudiPhoneUtils.isValidSaudiMobile(e164)) {
            return 'saudi_mobile_invalid'.tr();
          }
          return null;
        },
      ),
    );
  }
}

/// Text field whose leading icon lights up while focused.
class AuthTextField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData icon;
  final IconData? focusedIcon;
  final bool obscurable;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final String? Function(String?)? validator;
  final Color fill;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    this.focusedIcon,
    this.obscurable = false,
    this.textInputAction = TextInputAction.done,
    this.onFieldSubmitted,
    this.validator,
    this.fill = kPlayfulCream,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _hasFocus = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    setState(() => _hasFocus = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: widget.obscurable && _obscure,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: _fieldText,
      decoration: authFieldDecoration(
        hint: widget.hint,
        fill: widget.fill,
        prefix: Icon(
          _hasFocus ? widget.focusedIcon ?? widget.icon : widget.icon,
          size: 22,
          color: _hasFocus ? kAuthEmber.last : kAuthBrown,
        ),
        suffix: widget.obscurable
            ? IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure ? Icons.visibility_off : Icons.visibility,
                  size: 22,
                  color: kAuthBrown,
                ),
              )
            : null,
      ),
      validator: widget.validator,
    );
  }
}

class AuthSubmitButton extends StatefulWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onTap;

  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onTap,
  });

  @override
  State<AuthSubmitButton> createState() => _AuthSubmitButtonState();
}

class _AuthSubmitButtonState extends State<AuthSubmitButton> {
  bool _pressed = false;

  void _setPressed(bool value) => setState(() => _pressed = value);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.isLoading ? null : (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.isLoading
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onTap();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: kAuthEmber),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: kAuthEmber.last.withValues(alpha: 0.3),
                offset: const Offset(0, 8),
                blurRadius: 18,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: widget.isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Text(
                  widget.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'MontserratArabic',
                  ),
                ),
        ),
      ),
    );
  }
}

class AuthLoadingOverlay extends StatelessWidget {
  const AuthLoadingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kAuthInk.withValues(alpha: 0.25),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: kPlayfulCream,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: kAuthEmber.last,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'loading'.tr(),
                style: const TextStyle(
                  color: kAuthInk,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'MontserratArabic',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAuthPeach, width: 1.5),
        ),
        child: const Icon(Icons.arrow_back_rounded, color: kAuthInk, size: 20),
      ),
    );
  }
}
