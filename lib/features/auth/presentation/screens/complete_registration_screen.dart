import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' as easy_localization;
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/auth_form_parts.dart';
import '../widgets/play_wristband.dart';
import '../../../../core/navigation/login_gate.dart';

class CompleteRegistrationScreen extends StatefulWidget {
  const CompleteRegistrationScreen({super.key});

  @override
  State<CompleteRegistrationScreen> createState() =>
      _CompleteRegistrationScreenState();
}

class _CompleteRegistrationScreenState
    extends State<CompleteRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmPasswordFocus = FocusNode();

  /// Off until the first failed submit, then errors clear as they are fixed.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  String? _getPhone() {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map<String, dynamic> && args['phone'] != null) {
      return args['phone'] as String;
    }
    return null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The strings below use tr() without a context; this rebuilds them when
    // the language changes.
    context.locale;
    final phone = _getPhone();
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (phone == null) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: AppColors.errorColor,
                ),
                const SizedBox(height: 16),
                Text(easy_localization.tr('phone_not_provided')),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(easy_localization.tr('back')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: kPlayfulCream,
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (!mounted) return;
            if (state is RegisterSuccess) {
              context.read<AuthCubit>().getProfile();
              LoginGate.goHomeAfterLogin(context);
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
                                child: Row(children: [AuthBackButton()]),
                              ),
                            ),
                            ListenableBuilder(
                              listenable: _nameController,
                              builder: (context, _) {
                                final name = _nameController.text.trim();
                                return PlayWristband(
                                  height: (screenHeight * 0.2).clamp(
                                    140.0,
                                    190.0,
                                  ),
                                  snapped: name.length >= 2,
                                  child: _PrintedName(name: name, phone: phone),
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
                                    easy_localization.tr(
                                      'complete_registration_tagline_top',
                                    ),
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 25,
                                      fontWeight: FontWeight.w900,
                                      color: kAuthInk,
                                      height: 1.25,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    easy_localization.tr(
                                      'complete_registration_subtitle',
                                    ),
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: kAuthBrown,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  AuthTextField(
                                    controller: _nameController,
                                    focusNode: _nameFocus,
                                    fill: Colors.white,
                                    hint: easy_localization.tr(
                                      'complete_registration_name_hint',
                                    ),
                                    icon: Icons.person_outline,
                                    focusedIcon: Icons.person,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) =>
                                        _passwordFocus.requestFocus(),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return easy_localization.tr(
                                          'complete_registration_name_required',
                                        );
                                      }
                                      if (value.trim().length < 2) {
                                        return easy_localization.tr(
                                          'complete_registration_name_too_short',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  AuthTextField(
                                    controller: _passwordController,
                                    focusNode: _passwordFocus,
                                    fill: Colors.white,
                                    hint: easy_localization.tr(
                                      'complete_registration_password_hint',
                                    ),
                                    icon: Icons.lock_outline,
                                    focusedIcon: Icons.lock,
                                    obscurable: true,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) =>
                                        _confirmPasswordFocus.requestFocus(),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return easy_localization.tr(
                                          'complete_registration_password_required',
                                        );
                                      }
                                      if (value.length < 6) {
                                        return easy_localization.tr(
                                          'complete_registration_password_too_short',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  AuthTextField(
                                    controller: _confirmPasswordController,
                                    focusNode: _confirmPasswordFocus,
                                    fill: Colors.white,
                                    hint: easy_localization.tr(
                                      'complete_registration_confirm_password_hint',
                                    ),
                                    icon: Icons.lock_reset,
                                    obscurable: true,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return easy_localization.tr(
                                          'complete_registration_confirm_password_required',
                                        );
                                      }
                                      if (value != _passwordController.text) {
                                        return easy_localization.tr(
                                          'complete_registration_password_mismatch',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  AuthSubmitButton(
                                    label: easy_localization.tr(
                                      'complete_registration_submit',
                                    ),
                                    isLoading: isLoading,
                                    onTap: () {
                                      if (_formKey.currentState!.validate()) {
                                        context
                                            .read<AuthCubit>()
                                            .completeRegistration(
                                              phone: phone,
                                              name: _nameController.text.trim(),
                                              password:
                                                  _passwordController.text,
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
                            SizedBox(height: bottom + 16),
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

class _PrintedName extends StatelessWidget {
  final String name;
  final String phone;

  const _PrintedName({required this.name, required this.phone});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name.isEmpty ? 'register_band_name'.tr() : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: name.isEmpty ? 0.55 : 1),
            fontSize: 21,
            fontWeight: FontWeight.w900,
            fontFamily: 'MontserratArabic',
          ),
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            authPrintedPhone(phone),
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ),
      ],
    );
  }
}
