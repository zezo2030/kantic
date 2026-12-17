import '../entities/payment_entities.dart';

abstract class PaymentRepository {
  Future<PaymentIntentEntity> createIntent({
    String? bookingId,
    String? eventRequestId,
    String? tripRequestId,
    String? subscriptionPurchaseId,
    String? subscriptionPlanId,
    String? offerBookingId,
    String? offerProductId,
    String? giftOrderId,
    bool? acceptedTerms,
    Map<String, dynamic>? eventRequestPayload,
    Map<String, dynamic>? tripRequestPayload,
    required String method,
  });

  Future<ConfirmPaymentResultEntity> confirm({
    String? bookingId,
    String? eventRequestId,
    String? tripRequestId,
    String? subscriptionPurchaseId,
    String? offerBookingId,
    String? giftOrderId,
    required String paymentId,
    String? chargeId,
    String? provider,
  });
}
