import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';

/// Text fit to show the user for [error], instead of `e.toString()` dumps
/// like "DioException [bad response]: ... status code of 403".
///
/// The API words its rejections for the user (recipient mismatch, coupon
/// expired, ...), so its `message` wins; connection problems get the
/// no-internet line; anything else gets [fallbackKey].
String userErrorMessage(Object error, {String fallbackKey = 'something_went_wrong'}) {
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'no_internet_connection'.tr();
      default:
        final message = _apiMessage(error.response?.data);
        return message ?? fallbackKey.tr();
    }
  }

  var text = error.toString().trim();
  if (text.startsWith('Exception: ')) {
    text = text.substring('Exception: '.length).trim();
  }
  if (text.isEmpty || text.contains('DioException') || text.contains('Error: ')) {
    return fallbackKey.tr();
  }
  return text;
}

String? _apiMessage(dynamic payload) {
  if (payload is! Map) return null;
  final raw = payload['message'];
  if (raw == null) return null;
  final text = raw is List
      ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).join('\n')
      : raw.toString().trim();
  return text.isEmpty ? null : text;
}
