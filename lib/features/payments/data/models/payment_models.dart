// Payment data models and requests
class CreatePaymentIntentRequestModel {
  final String? bookingId;
  final String? eventRequestId;
  final String? tripRequestId;
  final String? subscriptionPurchaseId;
  final String? subscriptionPlanId;
  final String? offerBookingId;
  final String? offerProductId;
  final String? giftOrderId;
  final bool? acceptedTerms;
  final Map<String, dynamic>? eventRequestPayload;
  final Map<String, dynamic>? tripRequestPayload;
  final String method; // credit_card / wallet

  CreatePaymentIntentRequestModel({
    this.bookingId,
    this.eventRequestId,
    this.tripRequestId,
    this.subscriptionPurchaseId,
    this.subscriptionPlanId,
    this.offerBookingId,
    this.offerProductId,
    this.giftOrderId,
    this.acceptedTerms,
    this.eventRequestPayload,
    this.tripRequestPayload,
    required this.method,
  });

  Map<String, dynamic> toJson() => {
    if (bookingId != null && bookingId!.isNotEmpty) 'bookingId': bookingId,
    if (eventRequestId != null && eventRequestId!.isNotEmpty)
      'eventRequestId': eventRequestId,
    if (tripRequestId != null && tripRequestId!.isNotEmpty)
      'tripRequestId': tripRequestId,
    if (subscriptionPurchaseId != null &&
        subscriptionPurchaseId!.isNotEmpty)
      'subscriptionPurchaseId': subscriptionPurchaseId,
    if (subscriptionPlanId != null && subscriptionPlanId!.isNotEmpty)
      'subscriptionPlanId': subscriptionPlanId,
    if (offerBookingId != null && offerBookingId!.isNotEmpty)
      'offerBookingId': offerBookingId,
    if (offerProductId != null && offerProductId!.isNotEmpty)
      'offerProductId': offerProductId,
    if (giftOrderId != null && giftOrderId!.isNotEmpty)
      'giftOrderId': giftOrderId,
    if (acceptedTerms != null) 'acceptedTerms': acceptedTerms,
    if (eventRequestPayload != null && eventRequestPayload!.isNotEmpty)
      'eventRequestPayload': eventRequestPayload,
    if (tripRequestPayload != null && tripRequestPayload!.isNotEmpty)
      'tripRequestPayload': tripRequestPayload,
    'method': method,
  };
}

class PaymentIntentResponseModel {
  final String paymentId;
  final String chargeId;
  final String? redirectUrl;
  final String? provider;
  final String? flowType;
  final Map<String, dynamic>? walletSessionData;
  /// Payable amount in major units (e.g. SAR), from backend — must match Moyasar charge for confirm.
  final double? amount;

  PaymentIntentResponseModel({
    required this.paymentId,
    required this.chargeId,
    this.redirectUrl,
    this.provider,
    this.flowType,
    this.walletSessionData,
    this.amount,
  });

  static double? _parseAmount(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  factory PaymentIntentResponseModel.fromJson(Map<String, dynamic> json) {
    // API may wrap data with { data: {...} }
    final Map<String, dynamic> data = json['data'] is Map<String, dynamic>
        ? json['data']
        : json;
    return PaymentIntentResponseModel(
      paymentId: data['paymentId']?.toString() ?? data['id']?.toString() ?? '',
      chargeId: data['chargeId']?.toString() ??
          data['gatewayRef']?.toString() ??
          data['clientSecret']?.toString() ??
          '',
      redirectUrl:
          data['redirectUrl']?.toString() ??
          data['redirect_url']?.toString() ??
          data['url']?.toString(),
      provider: data['provider']?.toString(),
      flowType: data['flowType']?.toString(),
      walletSessionData: data['walletSessionData'] is Map<String, dynamic>
          ? data['walletSessionData'] as Map<String, dynamic>
          : data['walletSessionData'] is Map
              ? Map<String, dynamic>.from(data['walletSessionData'] as Map)
              : null,
      amount: _parseAmount(data['amount']),
    );
  }
}

class ConfirmPaymentRequestModel {
  final String? bookingId;
  final String? eventRequestId;
  final String? tripRequestId;
  final String? subscriptionPurchaseId;
  final String? offerBookingId;
  final String? giftOrderId;
  final String paymentId;
  final String? chargeId;
  final String? provider;

  ConfirmPaymentRequestModel({
    this.bookingId,
    this.eventRequestId,
    this.tripRequestId,
    this.subscriptionPurchaseId,
    this.offerBookingId,
    this.giftOrderId,
    required this.paymentId,
    this.chargeId,
    this.provider,
  });

  Map<String, dynamic> toJson() => {
    if (bookingId != null && bookingId!.isNotEmpty) 'bookingId': bookingId,
    if (eventRequestId != null && eventRequestId!.isNotEmpty)
      'eventRequestId': eventRequestId,
    if (tripRequestId != null && tripRequestId!.isNotEmpty)
      'tripRequestId': tripRequestId,
    if (subscriptionPurchaseId != null &&
        subscriptionPurchaseId!.isNotEmpty)
      'subscriptionPurchaseId': subscriptionPurchaseId,
    if (offerBookingId != null && offerBookingId!.isNotEmpty)
      'offerBookingId': offerBookingId,
    if (giftOrderId != null && giftOrderId!.isNotEmpty)
      'giftOrderId': giftOrderId,
    'paymentId': paymentId,
    if (provider != null && provider!.trim().isNotEmpty) 'provider': provider,
    if (chargeId != null && chargeId!.trim().isNotEmpty)
      'gatewayPayload': {
        if (provider != null && provider!.trim().isNotEmpty)
          'provider': provider,
        'moyasarPaymentId': chargeId,
        'paymentId': chargeId,
      },
  };
}

class ConfirmPaymentResponseModel {
  final bool success;
  final String? transactionId;
  final DateTime? paidAt;
  final String? eventRequestId;
  final String? tripRequestId;
  final String? subscriptionPurchaseId;
  final String? offerBookingId;
  final String? message;

  ConfirmPaymentResponseModel({
    required this.success,
    this.transactionId,
    this.paidAt,
    this.eventRequestId,
    this.tripRequestId,
    this.subscriptionPurchaseId,
    this.offerBookingId,
    this.message,
  });

  factory ConfirmPaymentResponseModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = json['data'] is Map<String, dynamic>
        ? json['data']
        : json;
    return ConfirmPaymentResponseModel(
      success: data['success'] == true,
      transactionId: data['transactionId']?.toString(),
      paidAt: data['paidAt'] != null
          ? DateTime.tryParse(data['paidAt'].toString())
          : null,
      eventRequestId: data['eventRequestId']?.toString(),
      tripRequestId: data['tripRequestId']?.toString(),
      subscriptionPurchaseId: data['subscriptionPurchaseId']?.toString(),
      offerBookingId: data['offerBookingId']?.toString(),
      // A non-2xx confirm carries no `data` wrapper, and a 2xx one may still
      // report success:false with an explanation next to it.
      message: extractApiMessage(data) ?? extractApiMessage(json),
    );
  }
}

/// Pulls the server's human-readable `message` out of an API payload.
/// NestJS validation errors arrive as a list, so those are joined instead of
/// stringified into `[...]`.
String? extractApiMessage(dynamic payload) {
  if (payload is! Map) return null;
  final raw = payload['message'];
  if (raw == null) return null;
  final text = raw is List
      ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).join('\n')
      : raw.toString().trim();
  return text.isEmpty ? null : text;
}
