import 'package:dio/dio.dart';
import '../services/app_info.dart';
import '../services/force_update_service.dart';
import '../storage/secure_storage_service.dart';
import '../constants/api_constants.dart';

class ApiInterceptor extends Interceptor {
  final SecureStorageService _storageService = SecureStorageService();

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Identify the client + version so the backend's server-side gate can
    // reject too-old builds.
    options.headers['X-App-Name'] = AppInfo.appName;
    options.headers['X-App-Version'] = AppInfo.version;
    options.headers['X-App-Platform'] = AppInfo.platform;

    // Add authorization header if token exists
    final token = await _storageService.getAccessToken();
    if (token != null) {
      options.headers[ApiConstants.authorizationHeader] =
          '${ApiConstants.bearerPrefix}$token';
    }

    super.onRequest(options, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // 426 Upgrade Required - server rejected this build as too old. Flip the
    // force-update gate so UpdateGate shows the blocking screen immediately.
    if (err.response?.statusCode == 426) {
      final data = err.response?.data;
      if (data is Map) {
        final storeUrl = (data['storeUrl'] ?? '').toString();
        if (storeUrl.isNotEmpty) {
          ForceUpdateService.instance.storeUrl = storeUrl;
        }
        final message = (data['message'] ?? '').toString();
        if (message.isNotEmpty) {
          ForceUpdateService.instance.updateMessage = message;
        }
      }
      ForceUpdateService.instance.updateRequired.value = true;
      super.onError(err, handler);
      return;
    }

    // Handle 401 errors - token expired. Auth endpoints answer 401 for wrong
    // credentials / OTP, which a token refresh can't fix.
    final isAuthEndpoint = err.requestOptions.path.contains('/auth/');
    if (err.response?.statusCode == 401 &&
        !isAuthEndpoint &&
        err.requestOptions.extra[_retriedKey] != true) {
      final newAccessToken = await _refreshAccessToken();
      if (newAccessToken != null) {
        // Retry original request with new token. Its own outcome (a 404, 409,
        // ...) goes back to the caller as-is: the session is fine.
        final options = err.requestOptions
          ..extra[_retriedKey] = true
          ..headers[ApiConstants.authorizationHeader] =
              '${ApiConstants.bearerPrefix}$newAccessToken';
        try {
          final retryResponse = await _plainDio().fetch(options);
          handler.resolve(retryResponse);
        } on DioException catch (retryError) {
          handler.next(retryError);
        }
        return;
      }
    }

    super.onError(err, handler);
  }

  static const _retriedKey = 'auth_retried';

  /// Called once the refresh token is rejected and the tokens were cleared,
  /// so the app can leave its signed-in state (set from main.dart).
  static void Function()? onSessionExpired;

  /// One refresh shared by every request that hit 401 at the same time.
  static Future<String?>? _refreshInFlight;

  Future<String?> _refreshAccessToken() {
    return _refreshInFlight ??= _doRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<String?> _doRefresh() async {
    final refreshToken = await _storageService.getRefreshToken();
    if (refreshToken == null) return null;
    try {
      final response = await _plainDio().post(
        '${ApiConstants.baseUrl}${ApiConstants.refreshTokenEndpoint}',
        data: {'refreshToken': refreshToken},
      );
      final dynamic responseData = response.data;
      final Map<String, dynamic> json = responseData is Map<String, dynamic>
          ? (responseData['data'] is Map<String, dynamic>
                ? responseData['data'] as Map<String, dynamic>
                : responseData)
          : <String, dynamic>{};
      final newAccessToken = json['accessToken']?.toString();
      if (newAccessToken == null || newAccessToken.isEmpty) return null;
      await _storageService.saveTokens(
        newAccessToken,
        json['refreshToken']?.toString() ?? refreshToken,
      );
      return newAccessToken;
    } on DioException catch (e) {
      // Only a definite "no" from the server ends the session; a timeout or
      // lost connection used to wipe the tokens and sign the user out.
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await _storageService.clearTokens();
        onSessionExpired?.call();
      }
      return null;
    }
  }

  Dio _plainDio() => Dio(
    BaseOptions(
      connectTimeout: Duration(milliseconds: ApiConstants.connectTimeout),
      receiveTimeout: Duration(milliseconds: ApiConstants.receiveTimeout),
      sendTimeout: Duration(milliseconds: ApiConstants.sendTimeout),
    ),
  );
}
