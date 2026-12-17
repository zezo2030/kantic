import 'package:easy_localization/easy_localization.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/widgets/reward_offer.dart';
import '../models/payment_models.dart';
import '../../../../core/utils/user_error_message.dart';

abstract class PaymentRemoteDataSource {
  Future<PaymentIntentResponseModel> createPaymentIntent(
    CreatePaymentIntentRequestModel request,
  );

  Future<ConfirmPaymentResponseModel> confirmPayment(
    ConfirmPaymentRequestModel request,
  );
}

/// A confirm call the server rejected, carrying the message it sent back.
/// The API maps issuer declines to an actionable sentence (insufficient funds,
/// bank declined, 3DS expired, ...), so [message] is meant to reach the user
/// as-is rather than being replaced by generic copy.
class PaymentConfirmException implements Exception {
  PaymentConfirmException(this.message, {this.isOutcomeUnknown = false});

  final String message;

  /// True when the request never got a verdict (timeout / no connection), so
  /// the payment may well have gone through - the user must not be told it
  /// failed.
  final bool isOutcomeUnknown;

  @override
  String toString() => message;
}

class PaymentRemoteDataSourceImpl implements PaymentRemoteDataSource {
  final Dio dio;

  PaymentRemoteDataSourceImpl({required this.dio});

  @override
  Future<PaymentIntentResponseModel> createPaymentIntent(
    CreatePaymentIntentRequestModel request,
  ) async {
    try {
      final payload = request.toJson();
      // The keep/gift choice made on the checkout page's reward card.
      final reward = RewardChoice.pending;
      if (reward != null) payload['reward'] = reward;
      final response = await dio.post(
        '${ApiConstants.baseUrl}/payments/intent',
        data: payload,
        options: Options(contentType: Headers.jsonContentType),
      );
      if (response.data == null) {
        throw Exception('Payment intent response is null');
      }
      return PaymentIntentResponseModel.fromJson(response.data);
    } on DioException catch (e) {
      // The server's reason ("Insufficient wallet balance", "Booking not
      // payable", ...) instead of Dio's "status code of 400" text.
      throw Exception(userErrorMessage(e, fallbackKey: 'payment_failed_title'));
    }
  }

  @override
  Future<ConfirmPaymentResponseModel> confirmPayment(
    ConfirmPaymentRequestModel request,
  ) async {
    try {
      // استخدام timeout أطول لطلبات تأكيد الدفع
      // لأن الباك إند قد يحتاج للتحقق من Tap Payments API
      final response = await dio.post(
        '${ApiConstants.baseUrl}/payments/confirm',
        data: request.toJson(),
        options: Options(
          contentType: Headers.jsonContentType,
          // timeout أطول: 60 ثانية للاتصال و 90 ثانية للاستقبال
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 90),
        ),
      );
      if (response.data == null) {
        throw Exception('Confirm payment response is null');
      }
      return ConfirmPaymentResponseModel.fromJson(response.data);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw PaymentConfirmException(
          'err_payment_connection_timeout'.tr(),
          isOutcomeUnknown: true,
        );
      }

      // The API answers a rejected confirm with the issuer's reason mapped to a
      // sentence the user can act on; `e.message` is Dio's own "Http status
      // error [400]" text, so reading it instead threw that reason away.
      final serverMessage = extractApiMessage(e.response?.data);
      if (serverMessage != null) {
        throw PaymentConfirmException(serverMessage);
      }
      throw PaymentConfirmException('Confirm payment failed: ${e.message}');
    }
  }
}
