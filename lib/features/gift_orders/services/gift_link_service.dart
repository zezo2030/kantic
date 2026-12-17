import 'package:get_it/get_it.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/storage/secure_storage_service.dart';

class GiftLinkService {
  GiftLinkService({SecureStorageService? storageService})
    : _storageService = storageService ?? GetIt.instance<SecureStorageService>();

  final SecureStorageService _storageService;

  String? extractClaimToken(Uri uri) {
    final token = uri.queryParameters['token']?.trim();
    if (token == null || token.isEmpty) {
      return null;
    }

    final isGiftScheme = uri.scheme == 'loopmsq' && uri.host == 'gift';
    // Android's intent filter uses pathPrefix, so "/gift/claim/" opens the app.
    final isGiftHttp = uri.scheme.startsWith('http') &&
        uri.path.startsWith('/gift/claim');
    final isGiftPath = uri.path == '/claim' || uri.path == 'claim';

    if (isGiftScheme || isGiftHttp || isGiftPath) {
      return token;
    }

    return null;
  }

  String buildHttpsClaimUrl(String token) {
    return '${ApiConstants.appBaseUrl}/gift/claim?token=${Uri.encodeComponent(token)}';
  }

  Future<void> rememberPendingClaimToken(String token) {
    return _storageService.savePendingGiftClaimToken(token);
  }

  Future<String?> getPendingClaimToken() {
    return _storageService.getPendingGiftClaimToken();
  }

  Future<void> clearPendingClaimToken() {
    return _storageService.clearPendingGiftClaimToken();
  }
}
