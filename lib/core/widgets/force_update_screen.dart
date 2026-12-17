import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/force_update_service.dart';
import '../theme/app_colors.dart';

/// Full-screen, non-dismissible gate shown when a mandatory update is required.
///
/// The user cannot navigate away or back out of it — the only path forward is
/// updating the app from the store.
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key});

  Future<void> _openStore(BuildContext context) async {
    final String url = ForceUpdateService.instance.storeUrl;
    if (url.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('could_not_open_store'.tr())));
      return;
    }

    final Uri uri = Uri.parse(url);
    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('could_not_open_store'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final String customMessage = ForceUpdateService.instance.updateMessage;

    // Block the hardware/OS back button — the update is mandatory.
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.luxuryBackground,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 110,
                  height: 110,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryRed.withValues(alpha: 0.12),
                  ),
                  child: const Icon(
                    Iconsax.arrow_circle_up,
                    size: 56,
                    color: AppColors.primaryRed,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'force_update_title'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.luxuryTextPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  customMessage.isNotEmpty
                      ? customMessage
                      : 'force_update_subtitle'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    height: 1.6,
                    fontWeight: FontWeight.w500,
                    color: AppColors.luxuryTextSecondary,
                  ),
                ),
                const SizedBox(height: 40),
                ElevatedButton.icon(
                  onPressed: () => _openStore(context),
                  icon: const Icon(Iconsax.export_3, size: 20),
                  label: Text('update_now'.tr()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
