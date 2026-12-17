import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

/// Caches the installed app version and platform once at startup so request
/// interceptors can attach them synchronously to every outgoing request.
///
/// The backend's server-side version gate reads these (`X-App-Version` /
/// `X-App-Platform`) to decide whether a build is too old. See [AppInfo.init],
/// which must be awaited in `main()` before `runApp`.
class AppInfo {
  AppInfo._();

  /// Logical app identifier sent as `X-App-Name`. Distinguishes the customer
  /// app from the staff app on the shared backend.
  static const String appName = 'customer';

  /// Installed semantic version (e.g. "2.1.0"). Defaults until [init] runs.
  static String version = '0.0.0';

  /// Current platform: `ios` or `android`.
  static String platform = 'android';

  /// Loads version/platform once. Never throws — falls back to defaults so a
  /// failure here can never block app startup.
  static Future<void> init() async {
    try {
      platform = Platform.isIOS ? 'ios' : 'android';
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) version = info.version;
    } catch (_) {
      // Keep defaults.
    }
  }
}
