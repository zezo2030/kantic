import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  String _selectedLanguage = 'ar';

  @override
  void initState() {
    super.initState();
    _initializeForm();
    // The preview card mirrors the fields as the user types.
    for (final c in [_nameController, _emailController, _phoneController]) {
      c.addListener(() => setState(() {}));
    }
  }

  void _initializeForm() {
    final authState = context.read<AuthCubit>().state;
    if (authState is Authenticated) {
      _nameController.text = authState.user.name;
      _emailController.text = authState.user.email;
      if (authState.user.phone != null) {
        _phoneController.text = authState.user.phone!;
      }
      _selectedLanguage = authState.user.language;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: BlocListener<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is ProfileUpdated) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('profile_updated_successfully'.tr()),
                  backgroundColor: Colors.green,
                ),
              );
            } else if (state is ProfileUpdateError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message.tr()),
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
              );
            }
          },
          child: SafeArea(
            child: Column(
              children: [
                _buildTopBar(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PreviewCard(
                            name: _nameController.text.trim(),
                            phone: _phoneController.text.trim(),
                            email: _emailController.text.trim(),
                          )
                              .animate()
                              .fadeIn(duration: 350.ms)
                              .slideY(begin: -0.08, end: 0),
                          const SizedBox(height: 26),
                          _buildSectionTitle('personal_information'.tr()),
                          const SizedBox(height: 12),
                          _FieldTile(
                            controller: _nameController,
                            label: 'name'.tr(),
                            hint: 'name_hint'.tr(),
                            icon: Iconsax.user,
                            tint: const Color(0xFFFF8A00),
                            textInputAction: TextInputAction.next,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'name_required'.tr();
                              }
                              if (value.trim().length < 2) {
                                return 'name_too_short'.tr();
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _FieldTile(
                            controller: _emailController,
                            label: 'email'.tr(),
                            hint: 'email_hint'.tr(),
                            icon: Iconsax.sms,
                            tint: const Color(0xFF6366F1),
                            ltr: true,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) return null;
                              if (!RegExp(
                                r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                              ).hasMatch(trimmed)) {
                                return 'email_invalid'.tr();
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _FieldTile(
                            controller: _phoneController,
                            label: 'phone'.tr(),
                            hint: 'phone_hint'.tr(),
                            icon: Iconsax.call,
                            tint: const Color(0xFF16A34A),
                            ltr: true,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'phone_required'.tr();
                              }
                              final digits =
                                  value.replaceAll(RegExp(r'[^0-9+]'), '');
                              if (digits.length < 8) {
                                return 'phone_too_short'.tr();
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 26),
                          _buildSectionTitle('preferred_language'.tr()),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _LanguageTile(
                                  flag: '🇸🇦',
                                  title: 'language_arabic'.tr(),
                                  code: 'AR',
                                  selected: _selectedLanguage == 'ar',
                                  onTap: () => _pickLanguage('ar'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _LanguageTile(
                                  flag: '🇺🇸',
                                  title: 'language_english'.tr(),
                                  code: 'EN',
                                  selected: _selectedLanguage == 'en',
                                  onTap: () => _pickLanguage('en'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _buildSaveBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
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
              child: const Icon(Icons.close_rounded, color: _ink, size: 22),
            ),
          ),
          Expanded(
            child: Text(
              'edit_profile'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 18,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _ember,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: _ink,
          ),
        ),
      ],
    );
  }

  Widget _buildSaveBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          final isLoading = state is ProfileUpdating;
          return GestureDetector(
            onTap: isLoading ? null : _saveProfile,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Iconsax.tick_circle5,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'update_profile'.tr(),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _pickLanguage(String value) {
    HapticFeedback.selectionClick();
    setState(() => _selectedLanguage = value);
  }

  void _saveProfile() {
    if (_formKey.currentState!.validate()) {
      final emailTrimmed = _emailController.text.trim();
      context.read<AuthCubit>().updateProfile(
        name: _nameController.text.trim(),
        email: emailTrimmed.isEmpty ? null : emailTrimmed,
        language: _selectedLanguage,
        phone: _phoneController.text.trim(),
      );
    }
  }
}

/// Membership-style card that previews the edited details live.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.name,
    required this.phone,
    required this.email,
  });

  final String name;
  final String phone;
  final String email;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Container(
      height: 190,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: _ember,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            // Soft circles for depth.
            PositionedDirectional(
              end: -40,
              top: -50,
              child: _Blob(size: 170, alpha: 0.12),
            ),
            PositionedDirectional(
              start: -30,
              bottom: -60,
              child: _Blob(size: 140, alpha: 0.08),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _sun, width: 3),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            initial,
                            key: ValueKey(initial),
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: _ember.last,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          name.isEmpty ? 'name'.tr() : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: name.isEmpty
                                ? Colors.white.withValues(alpha: 0.6)
                                : Colors.white,
                          ),
                        ),
                      ),
                      const Icon(Iconsax.scan_barcode,
                          color: Colors.white70, size: 26),
                    ],
                  ),
                  const Spacer(),
                  _CardLine(icon: Iconsax.call, text: phone),
                  const SizedBox(height: 8),
                  _CardLine(icon: Iconsax.sms, text: email),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: alpha),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _CardLine extends StatelessWidget {
  const _CardLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text.isEmpty ? '—' : text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ],
    );
  }
}

/// White tile with a tinted icon, the label and an underline-free input.
class _FieldTile extends StatefulWidget {
  const _FieldTile({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.tint,
    this.ltr = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final Color tint;
  final bool ltr;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;

  @override
  State<_FieldTile> createState() => _FieldTileState();
}

class _FieldTileState extends State<_FieldTile> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        final error = field.errorText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 14, 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: error != null
                      ? const Color(0xFFDC2626)
                      : focused
                          ? _ember.first
                          : _peach,
                  width: focused || error != null ? 2 : 1.5,
                ),
                boxShadow: focused
                    ? [
                        BoxShadow(
                          color: _ember.first.withValues(alpha: 0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: focused
                          ? widget.tint
                          : widget.tint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      widget.icon,
                      size: 20,
                      color: focused ? Colors.white : widget.tint,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _brown,
                          ),
                        ),
                        TextField(
                          controller: widget.controller,
                          focusNode: _focus,
                          keyboardType: widget.keyboardType,
                          textInputAction: widget.textInputAction,
                          textDirection:
                              widget.ltr ? TextDirection.ltr : null,
                          textAlign: widget.ltr &&
                                  Directionality.of(context) ==
                                      TextDirection.rtl
                              ? TextAlign.right
                              : TextAlign.start,
                          onChanged: field.didChange,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: widget.hint,
                            hintStyle: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _brown.withValues(alpha: 0.5),
                            ),
                            // Override the app-wide boxed input theme.
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding:
                                const EdgeInsets.only(top: 4, bottom: 8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, top: 6),
                child: Row(
                  children: [
                    const Icon(Iconsax.info_circle,
                        size: 14, color: Color(0xFFDC2626)),
                    const SizedBox(width: 6),
                    Text(
                      error,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms).shakeX(hz: 4, amount: 3),
          ],
        );
      },
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.flag,
    required this.title,
    required this.code,
    required this.selected,
    required this.onTap,
  });

  final String flag;
  final String title;
  final String code;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        decoration: BoxDecoration(
          color: selected ? _ink : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? _ink : _peach, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(flag, style: const TextStyle(fontSize: 30)),
                const Spacer(),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected ? _sun : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? _sun : _peach,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded, size: 15, color: _ink)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: selected ? Colors.white : _ink,
              ),
            ),
            Text(
              code,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: selected ? _sun : _brown,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
