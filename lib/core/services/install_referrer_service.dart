import 'dart:io';

import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/secure_storage_service.dart';

/// A campaign link opened without the app goes through Google Play, which
/// hands the link's `referrer` to the app after the install. iOS has no
/// equivalent: there the campaign is matched by phone number, or typed.
abstract final class InstallReferrerService {
  static const channel = MethodChannel('com.company.kinetic/install_referrer');
  static const _checkedKey = 'install_referrer_checked';

  /// The `campaign_code` of a Play referrer string, or null.
  static String? campaignCode(String? referrer) {
    if (referrer == null || referrer.isEmpty) return null;
    try {
      final code = Uri.splitQueryString(referrer)['campaign_code']?.trim();
      return code != null && RegExp(r'^[A-Za-z0-9_-]{1,50}$').hasMatch(code)
          ? code
          : null;
    } catch (_) {
      return null; // not a query string
    }
  }

  /// Once per install: keeps the code for checkout, like an opened link.
  static Future<void> saveCampaignCode() async {
    if (!Platform.isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_checkedKey) ?? false) return;
      final code = campaignCode(await channel.invokeMethod<String>('get'));
      if (code != null) {
        final storage = GetIt.instance<SecureStorageService>();
        // A link opened in the app is newer than the install.
        if (await storage.getPendingCampaignCode() == null) {
          await storage.savePendingCampaignCode(code);
        }
      }
      await prefs.setBool(_checkedKey, true);
    } catch (_) {
      // Play unavailable: try again on the next start.
    }
  }
}
