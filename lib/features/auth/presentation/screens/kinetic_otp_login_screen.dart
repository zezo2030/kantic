import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' as easy_localization;
import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/saudi_phone_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/auth_form_parts.dart';
import '../widgets/language_switcher.dart';
import '../widgets/play_wristband.dart';

class KineticOtpLoginScreen extends StatefulWidget {
  const KineticOtpLoginScreen({super.key});

  @override
  State<KineticOtpLoginScreen> createState() => _KineticOtpLoginScreenState();
}

class _KineticOtpLoginScreenState extends State<KineticOtpLoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _localPhoneController = TextEditingController();
  final FocusNode _phoneFocus = FocusNode();

  /// Off until the first failed submit, then errors clear as they are fixed.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  @override
  void dispose() {
    _localPhoneController.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The strings below use tr() without a context; this rebuilds them when
    // the language changes.
    context.locale;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: kPlayfulCream,
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is OtpSent) {
              Navigator.pushNamed(
                context,
                '/otp-verify-kinetic',
                arguments: <String, dynamic>{
                  'phone': state.phone,
                  'isRegistration': false,
                },
              );
            } else if (state is AuthError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(easy_localization.tr(state.message)),
                      ),
                    ],
                  ),
                  backgroundColor: AppColors.errorColor,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  margin: const EdgeInsets.all(16),
                  duration: const Duration(seconds: 4),
                ),
              );
            }
          },
          builder: (context, state) {
            final bool isLoading = state is AuthLoading;

            return Stack(
              children: [
                CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _autovalidate,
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
                                child: Row(
                                  children: [
                                    AuthBackButton(),
                                    Spacer(),
                                    LanguageSwitcher(),
                                  ],
                                ),
                              ),
                            ),
                            ListenableBuilder(
                              listenable: _localPhoneController,
                              builder: (context, _) {
                                final national =
                                    SaudiPhoneUtils.stripToNationalDigits(
                                      _localPhoneController.text,
                                    );
                                return PlayWristband(
                                  height: (screenHeight * 0.3).clamp(
                                    170.0,
                                    260.0,
                                  ),
                                  snapped: SaudiPhoneUtils.isValidSaudiMobile(
                                    SaudiPhoneUtils.toE164(national),
                                  ),
                                  child: _PrintedPhone(national: national),
                                );
                              },
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'create_account'.tr(),
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      color: kAuthInk,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'register_subtitle'.tr(),
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: kAuthBrown,
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  AuthPhoneField(
                                    controller: _localPhoneController,
                                    focusNode: _phoneFocus,
                                    fill: Colors.white,
                                  ),
                                  const SizedBox(height: 16),
                                  AuthSubmitButton(
                                    label: 'create_account'.tr(),
                                    isLoading: isLoading,
                                    onTap: () {
                                      if (_formKey.currentState!.validate()) {
                                        context.read<AuthCubit>().sendOtp(
                                          phone: SaudiPhoneUtils.toE164(
                                            _localPhoneController.text,
                                          ),
                                        );
                                      } else {
                                        setState(
                                          () => _autovalidate = AutovalidateMode
                                              .onUserInteraction,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(flex: 2),
                            Padding(
                              padding: EdgeInsets.only(
                                top: 12,
                                bottom: bottom + 14,
                              ),
                              child: _LoginLink(),
                            ),
                          ],
                        ),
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
}

/// The number as printed on the band: `+966 5XX XXX XXX`, with the digits
/// still to come left as faint placeholders.
class _PrintedPhone extends StatelessWidget {
  final String national;

  const _PrintedPhone({required this.national});

  @override
  Widget build(BuildContext context) {
    final printed = StringBuffer();
    final pending = StringBuffer();
    for (var i = 0; i < SaudiPhoneUtils.nationalLength; i++) {
      final target = i < national.length ? printed : pending;
      if (i == 3 || i == 6) target.write(' ');
      target.write(i < national.length ? national[i] : 'X');
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'register_band_title'.tr(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFamily: 'MontserratArabic',
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  fontFamily: 'MontserratArabic',
                ),
                children: [
                  TextSpan(text: '+${SaudiPhoneUtils.dialCodeDigits} $printed'),
                  TextSpan(
                    text: '$pending',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginLink extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'have_account'.tr(),
          style: const TextStyle(
            color: kAuthBrown,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamily: 'MontserratArabic',
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.login),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'login'.tr(),
            style: TextStyle(
              color: kAuthEmber.last,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ),
      ],
    );
  }
}
