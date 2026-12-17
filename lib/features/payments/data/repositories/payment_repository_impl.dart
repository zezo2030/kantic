import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_repository.dart';
import '../datasources/payment_remote_datasource.dart';
import '../models/payment_models.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  final PaymentRemoteDataSource remote;

  PaymentRepositoryImpl({required this.remote});

  @override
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
  }) async {
    final normalizedBookingId =
        (bookingId != null && bookingId.trim().isNotEmpty)
        ? bookingId.trim()
        : null;
    final normalizedEventRequestId =
        (eventRequestId != null && eventRequestId.trim().isNotEmpty)
        ? eventRequestId.trim()
        : null;
    final normalizedTripRequestId =
        (tripRequestId != null && tripRequestId.trim().isNotEmpty)
        ? tripRequestId.trim()
        : null;
    final normalizedSubPurchase =
        (subscriptionPurchaseId != null &&
            subscriptionPurchaseId.trim().isNotEmpty)
        ? subscriptionPurchaseId.trim()
        : null;
    final normalizedSubPlan =
        (subscriptionPlanId != null && subscriptionPlanId.trim().isNotEmpty)
        ? subscriptionPlanId.trim()
        : null;
    final normalizedOfferBooking =
        (offerBookingId != null && offerBookingId.trim().isNotEmpty)
        ? offerBookingId.trim()
        : null;
    final normalizedOfferProduct =
        (offerProductId != null && offerProductId.trim().isNotEmpty)
        ? offerProductId.trim()
        : null;
    final normalizedGiftOrder =
        (giftOrderId != null && giftOrderId.trim().isNotEmpty)
        ? giftOrderId.trim()
        : null;

    if (normalizedBookingId == null &&
        normalizedEventRequestId == null &&
        normalizedTripRequestId == null &&
        normalizedSubPurchase == null &&
        normalizedSubPlan == null &&
        normalizedOfferBooking == null &&
        normalizedOfferProduct == null &&
        normalizedGiftOrder == null &&
        eventRequestPayload == null &&
        tripRequestPayload == null) {
      throw ArgumentError(
        'At least one payment context id is required',
      );
    }

    final req = CreatePaymentIntentRequestModel(
      bookingId: normalizedBookingId,
      eventRequestId: normalizedEventRequestId,
      tripRequestId: normalizedTripRequestId,
      subscriptionPurchaseId: normalizedSubPurchase,
      subscriptionPlanId: normalizedSubPlan,
      offerBookingId: normalizedOfferBooking,
      offerProductId: normalizedOfferProduct,
      giftOrderId: normalizedGiftOrder,
      acceptedTerms: acceptedTerms,
      eventRequestPayload: eventRequestPayload,
      tripRequestPayload: tripRequestPayload,
      method: method,
    );

    final res = await remote.createPaymentIntent(req);
    return PaymentIntentEntity(
      paymentId: res.paymentId,
      chargeId: res.chargeId,
      method: method,
      redirectUrl: res.redirectUrl,
      provider: res.provider,
      flowType: res.flowType,
      walletSessionData: res.walletSessionData,
      amount: res.amount,
    );
  }

  @override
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
  }) async {
    final normalizedBookingId =
        (bookingId != null && bookingId.trim().isNotEmpty)
        ? bookingId.trim()
        : null;
    final normalizedEventRequestId =
        (eventRequestId != null && eventRequestId.trim().isNotEmpty)
        ? eventRequestId.trim()
        : null;
    final normalizedTripRequestId =
        (tripRequestId != null && tripRequestId.trim().isNotEmpty)
        ? tripRequestId.trim()
        : null;
    final normalizedSubPurchase =
        (subscriptionPurchaseId != null &&
            subscriptionPurchaseId.trim().isNotEmpty)
        ? subscriptionPurchaseId.trim()
        : null;
    final normalizedOfferBooking =
        (offerBookingId != null && offerBookingId.trim().isNotEmpty)
        ? offerBookingId.trim()
        : null;
    final normalizedGiftOrder =
        (giftOrderId != null && giftOrderId.trim().isNotEmpty)
        ? giftOrderId.trim()
        : null;
    // For pay-first flows, we might not have a context ID until after confirmation.
    // The backend uses the payment context / deferred flow data.
    // So we only enforce that paymentId is present (checked by req constructor/types).

    final req = ConfirmPaymentRequestModel(
      bookingId: normalizedBookingId,
      eventRequestId: normalizedEventRequestId,
      tripRequestId: normalizedTripRequestId,
      subscriptionPurchaseId: normalizedSubPurchase,
      offerBookingId: normalizedOfferBooking,
      giftOrderId: normalizedGiftOrder,
      paymentId: paymentId,
      chargeId: chargeId,
      provider: provider,
    );
    try {
      final res = await remote.confirmPayment(req);
      return ConfirmPaymentResultEntity(
        success: res.success,
        transactionId: res.transactionId,
        paidAt: res.paidAt,
        eventRequestId: res.eventRequestId,
        tripRequestId: res.tripRequestId,
        subscriptionPurchaseId: res.subscriptionPurchaseId,
        offerBookingId: res.offerBookingId,
        message: res.message,
      );
    } on PaymentConfirmException catch (e) {
      // Reported as a failed result rather than rethrown: every caller already
      // branches on `success` from inside an async payment callback, where a
      // thrown exception went unhandled and the user saw nothing at all.
      return ConfirmPaymentResultEntity(
        success: false,
        message: e.message,
        outcomeUnknown: e.isOutcomeUnknown,
      );
    }
  }
}
