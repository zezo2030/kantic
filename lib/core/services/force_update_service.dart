import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../constants/api_constants.dart';
import '../network/dio_client.dart';

/// Drives the forced-update flow against our own backend.
///
/// On startup the app asks the backend for the minimum required version for the
/// current platform, compares it against the installed version, and — if the
/// installed version is older — flips [updateRequired] to `true`. The UI layer
/// ([UpdateGate]) then shows a non-dismissible update screen.
///
/// Expected backend endpoint: `GET {baseUrl}/app/version?platform=android|ios`
/// returning (optionally wrapped in a `data` object):
/// ```json
/// {
///   "minRequiredVersion": "2.1.0",
///   "storeUrl": "https://play.google.com/store/apps/details?id=com.kantic.app",
///   "message": ""
/// }
/// ```
/// Bump `minRequiredVersion` on the server to force users onto a new build — no
/// app release needed. Leaving it at "0.0.0"/empty disables the gate.
class ForceUpdateService {
  ForceUpdateService._();
  static final ForceUpdateService instance = ForceUpdateService._();

  // Fallback store URLs, used only if the backend (admin dashboard) doesn't
  // return one. The store links are normally configured from the dashboard.
  static const String _defaultAndroidStoreUrl =
      'https://play.google.com/store/apps/details?id=com.company.kinetic';
  // No reliable App Store id yet — leave empty and rely on the dashboard value.
  static const String _defaultIosStoreUrl = '';

  /// `true` when the installed version is below the minimum required version.
  final ValueNotifier<bool> updateRequired = ValueNotifier<bool>(false);

  /// Store URL to open for the current platform.
  String storeUrl = '';

  /// Optional custom message shown on the update screen (may be empty).
  String updateMessage = '';

  /// Fetches the minimum version from the backend and evaluates whether an
  /// update is required.
  ///
  /// Never throws and never blocks the app on failure: if anything goes wrong
  /// (no network, endpoint down, bad payload) the user is allowed in.
  Future<void> initialize() async {
    try {
      final bool isIos = Platform.isIOS;
      final String platform = isIos ? 'ios' : 'android';

      final response = await DioClient.instance.get(
        ApiConstants.appVersionEndpoint,
        queryParameters: {'platform': platform},
      );

      final Map<String, dynamic> data = _unwrap(response.data);
      if (data.isEmpty) {
        updateRequired.value = false;
        return;
      }

      final String minVersion =
          (data['minRequiredVersion'] ?? data['min_required_version'] ?? '0.0.0')
              .toString();

      storeUrl = (data['storeUrl'] ?? data['store_url'] ?? '').toString();
      if (storeUrl.isEmpty) {
        storeUrl = isIos ? _defaultIosStoreUrl : _defaultAndroidStoreUrl;
      }

      updateMessage = (data['message'] ?? '').toString();

      final info = await PackageInfo.fromPlatform();
      updateRequired.value = _isBelow(info.version, minVersion);
    } catch (_) {
      // Fail open — never lock users out because of a config/network error.
      updateRequired.value = false;
    }
  }

  /// Re-runs the check. Safe to call on app resume.
  Future<void> refresh() => initialize();

  /// Returns the response body as a map, unwrapping a `data` envelope if present.
  Map<String, dynamic> _unwrap(dynamic body) {
    if (body is Map<String, dynamic>) {
      final inner = body['data'];
      if (inner is Map<String, dynamic>) return inner;
      return body;
    }
    return <String, dynamic>{};
  }

  /// Returns `true` if [current] is strictly older than [minimum] using a
  /// 3-segment semantic comparison (major.minor.patch). Build numbers (the
  /// `+N` suffix) are ignored.
  bool _isBelow(String current, String minimum) {
    final List<int> c = _parse(current);
    final List<int> m = _parse(minimum);
    for (var i = 0; i < 3; i++) {
      if (c[i] < m[i]) return true;
      if (c[i] > m[i]) return false;
    }
    return false;
  }

  List<int> _parse(String version) {
    final String clean = version.split('+').first.trim();
    final List<String> parts = clean.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i].trim()) ?? 0;
    });
  }
}
