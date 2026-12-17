import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/auth/presentation/cubit/auth_state.dart';
import '../routes/app_route_generator.dart';
import '../theme/app_colors.dart';

/// Lets a guest browse freely and sign in only when an action needs an
/// account, then returns them to the same page (choices intact) and finishes
/// that action. Like the pending gift claim, the resume runs from the
/// app-wide AuthCubit listener in main.dart.
class LoginGate {
  LoginGate._();

  static Route<dynamic>? _origin;
  static VoidCallback? _resume;

  /// A guest is signing in to finish an action: the auth screens must not
  /// replace the stack with main, [resumeAfterLogin] brings them back.
  static bool get isPending => _origin != null;

  /// Runs [resume] now when signed in; otherwise asks the guest to sign in
  /// and runs it on this page after they do.
  static Future<void> requireLogin(
    BuildContext context,
    VoidCallback resume,
  ) async {
    if (context.read<AuthCubit>().state is Authenticated) {
      resume();
      return;
    }
    final origin = ModalRoute.of(context);
    if (origin == null) return;
    final goLogin = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _LoginRequiredSheet(),
    );
    if (goLogin != true || !context.mounted) return;

    _origin = origin;
    _resume = resume;
    await Navigator.of(context).pushNamed(AppRoutes.login);
    // Left the login screens without signing in: drop the action.
    if (identical(_origin, origin) &&
        (!context.mounted ||
            context.read<AuthCubit>().state is! Authenticated)) {
      _origin = null;
      _resume = null;
    }
  }

  /// Called on Authenticated. Pops back to the page the guest left and
  /// finishes their action; returns false when nothing was pending.
  static bool resumeAfterLogin(NavigatorState navigator) {
    if (_origin == null) return false;
    // After the frame, so the auth screens' own listeners have seen
    // [isPending] for this same state before it clears.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final origin = _origin;
      final resume = _resume;
      _origin = null;
      _resume = null;
      if (origin == null) return;
      if (!origin.isActive) {
        navigator.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
        return;
      }
      navigator.popUntil((route) => route == origin);
      resume?.call();
    });
    WidgetsBinding.instance.scheduleFrame();
    return true;
  }

  /// Where auth screens go after a successful sign in.
  static void goHomeAfterLogin(BuildContext context) {
    if (isPending) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.main,
      (route) => false,
    );
  }
}

class _LoginRequiredSheet extends StatelessWidget {
  const _LoginRequiredSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 44,
            color: AppColors.primaryRed,
          ),
          const SizedBox(height: 12),
          Text(
            'guest_login_title'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'guest_login_message'.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'guest_login_action'.tr(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('later'.tr()),
          ),
        ],
      ),
    );
  }
}
