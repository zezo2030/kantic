import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' as easy_localization;
import 'package:flutter_animate/flutter_animate.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/custom_toast.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/auth_form_parts.dart';
import '../widgets/play_wristband.dart';
import '../../../../core/navigation/login_gate.dart';

const _otpLength = 6;

class KineticOtpVerifyScreen extends StatefulWidget {
  final String phone;
  final bool isRegistration;

  const KineticOtpVerifyScreen({
    super.key,
    required this.phone,
    this.isRegistration = false,
  });

  @override
  State<KineticOtpVerifyScreen> createState() => _KineticOtpVerifyScreenState();
}

class _KineticOtpVerifyScreenState extends State<KineticOtpVerifyScreen> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _otpFocus = FocusNode();
  Timer? _timer;
  int _secondsLeft = 60;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _otpFocus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _otpFocus.removeListener(_onFocusChange);
    _otpFocus.dispose();
    super.dispose();
  }

  void _onFocusChange() => setState(() {});

  void _onOtpChanged(String value) {
    setState(() => _hasError = false);
    if (value.length == _otpLength) {
      _otpFocus.unfocus();
      _verify();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 0) {
        timer.cancel();
        setState(() {});
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  void _resendOtp() {
    if (widget.isRegistration) {
      context.read<AuthCubit>().registerSendOtp(phone: widget.phone);
    } else {
      context.read<AuthCubit>().sendOtp(phone: widget.phone);
    }
    setState(() => _secondsLeft = 60);
    _startTimer();
  }

  void _verify() {
    final otp = _otpController.text;
    if (otp.length != _otpLength) return;

    if (widget.isRegistration) {
      context.read<AuthCubit>().registerVerifyOtp(
        phone: widget.phone,
        otp: otp,
      );
    } else {
      context.read<AuthCubit>().verifyOtp(phone: widget.phone, otp: otp);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: kPlayfulCream,
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is RegistrationIncomplete) {
              Navigator.pushReplacementNamed(
                context,
                '/complete-registration',
                arguments: {'phone': state.phone},
              );
            } else if (state is OtpVerified) {
              final bool isNewUser = state.authResponse.isNewUser == true;
              if (isNewUser) {
                Navigator.pushReplacementNamed(
                  context,
                  '/complete-registration',
                  arguments: {'phone': widget.phone},
                );
              } else {
                LoginGate.goHomeAfterLogin(context);
              }
            } else if (state is RegisterSuccess) {
              LoginGate.goHomeAfterLogin(context);
            } else if (state is AuthError) {
              setState(() => _hasError = true);
              _otpController.clear();
              _otpFocus.requestFocus();

              final message = state.message.toLowerCase();
              if (message.contains('invalid') ||
                  message.contains('expired') ||
                  message.contains('otp') ||
                  message.contains('wrong') ||
                  message.contains('incorrect')) {
                CustomToast.showOtpError(
                  context,
                  message: easy_localization.tr('incorrect_number'),
                  onResend: _resendOtp,
                );
              } else {
                CustomToast.showError(
                  context,
                  message: easy_localization.tr('incorrect_number'),
                );
              }
            }
          },
          builder: (context, state) {
            final bool isLoading = state is AuthLoading;
            final digits = _otpController.text;

            return Stack(
              children: [
                CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.manual,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                16,
                                10,
                                8,
                                0,
                              ),
                              child: Row(children: [AuthBackButton()]),
                            ),
                          ),
                          PlayWristband(
                                height: (screenHeight * 0.2).clamp(
                                  150.0,
                                  190.0,
                                ),
                                snapped: false,
                                bare: true,
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: _OtpStuds(
                                        digits: digits,
                                        focused: _otpFocus.hasFocus,
                                      ),
                                    ),
                                    Positioned.fill(
                                      child: _hiddenField(isLoading),
                                    ),
                                  ],
                                ),
                              )
                              .animate(target: _hasError ? 1 : 0)
                              .shakeX(hz: 6, amount: 5, duration: 420.ms),
                          if (_hasError)
                            Text(
                              easy_localization.tr('incorrect_number'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.errorColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'MontserratArabic',
                              ),
                            ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  easy_localization.tr('one_step_left'),
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    color: kAuthInk,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  easy_localization.tr(
                                    'enter_sms_verification_code',
                                  ),
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: kAuthBrown,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _EditPhoneChip(
                                        phone: widget.phone,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    if (_secondsLeft > 0)
                                      _Countdown(seconds: _secondsLeft)
                                    else
                                      _ResendChip(onTap: _resendOtp),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                AnimatedOpacity(
                                  opacity: digits.length == _otpLength
                                      ? 1
                                      : 0.55,
                                  duration: const Duration(milliseconds: 200),
                                  child: AuthSubmitButton(
                                    label: widget.isRegistration
                                        ? easy_localization.tr('register')
                                        : easy_localization.tr('login'),
                                    isLoading: isLoading,
                                    onTap: _verify,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 2),
                          SizedBox(height: bottom + 16),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isLoading) const AuthLoadingOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }

  /// A single invisible field laid over the studs. It takes the keyboard,
  /// pasting and the SMS autofill; the studs only show what it holds.
  Widget _hiddenField(bool isLoading) {
    return Opacity(
      opacity: 0,
      child: AutofillGroup(
        child: TextField(
          controller: _otpController,
          focusNode: _otpFocus,
          readOnly: isLoading,
          autofocus: true,
          expands: true,
          maxLines: null,
          showCursor: false,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_otpLength),
          ],
          decoration: const InputDecoration.collapsed(hintText: ''),
          onTap: () => _otpController.selection = TextSelection.collapsed(
            offset: _otpController.text.length,
          ),
          onChanged: _onOtpChanged,
        ),
      ),
    );
  }
}

/// Six punched holes along the strap; each digit presses a stud into one.
class _OtpStuds extends StatelessWidget {
  final String digits;
  final bool focused;

  const _OtpStuds({required this.digits, required this.focused});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          for (var i = 0; i < _otpLength; i++)
            Expanded(
              child: Center(
                child: _Stud(
                  digit: i < digits.length ? digits[i] : null,
                  active: focused && i == digits.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stud extends StatelessWidget {
  static const _size = 44.0;

  final String? digit;
  final bool active;

  const _Stud({required this.digit, required this.active});

  @override
  Widget build(BuildContext context) {
    final hole = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: kAuthEmber.last.withValues(alpha: 0.55),
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: active ? 1 : 0.5),
          width: active ? 3 : 2,
        ),
      ),
    );

    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (active)
            hole
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scaleXY(begin: 0.9, end: 1.12, duration: 600.ms)
          else
            hole,
          AnimatedScale(
            scale: digit == null ? 0 : 1,
            duration: const Duration(milliseconds: 380),
            curve: Curves.elasticOut,
            child: Container(
              width: _size,
              height: _size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: kAuthInk.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                digit ?? '',
                style: TextStyle(
                  color: kAuthEmber.last,
                  fontSize: 22,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'MontserratArabic',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The number the code went to; tapping goes back to change it.
class _EditPhoneChip extends StatelessWidget {
  final String phone;

  const _EditPhoneChip({required this.phone});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kAuthPeach, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    easy_localization.tr('want_to_edit_entered_number'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kAuthBrown,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'MontserratArabic',
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      authPrintedPhone(phone),
                      maxLines: 1,
                      style: const TextStyle(
                        color: kAuthInk,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'MontserratArabic',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.edit_rounded, size: 18, color: kAuthEmber.last),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  final int seconds;

  const _Countdown({required this.seconds});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}',
        style: const TextStyle(
          color: kAuthBrown,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          fontFamily: 'MontserratArabic',
        ),
      ),
    );
  }
}

class _ResendChip extends StatelessWidget {
  final VoidCallback onTap;

  const _ResendChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: kAuthPeach,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.refresh_rounded, color: kAuthEmber.last, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  easy_localization.tr('resend_verification_code'),
                  maxLines: 2,
                  style: TextStyle(
                    color: kAuthEmber.last,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'MontserratArabic',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}
