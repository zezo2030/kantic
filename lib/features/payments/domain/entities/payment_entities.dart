// Payment domain entities
import 'package:equatable/equatable.dart';

class PaymentIntentEntity extends Equatable {
  final String paymentId;
  final String chargeId;
  final String method; // e.g., CREDIT_CARD
  final String? redirectUrl;
  final String? provider;
  final String? flowType;
  final Map<String, dynamic>? walletSessionData;
  /// Amount in major currency units (e.g. SAR) the server expects for this payment.
  final double? amount;

  const PaymentIntentEntity({
    required this.paymentId,
    required this.chargeId,
    required this.method,
    this.redirectUrl,
    this.provider,
    this.flowType,
    this.walletSessionData,
    this.amount,
  });

  bool get isRedirectFlow => flowType == 'redirect';

  bool get isEmbeddedWalletFlow => flowType == 'embedded_wallet';

  @override
  List<Object?> get props => [
        paymentId,
        chargeId,
        method,
        redirectUrl,
        provider,
        flowType,
        walletSessionData,
        amount,
      ];
}

class ConfirmPaymentResultEntity extends Equatable {
  final bool success;
  final String? transactionId;
  final DateTime? paidAt;
  final String? eventRequestId;
  final String? tripRequestId;
  final String? subscriptionPurchaseId;
  final String? offerBookingId;

  /// Ready-to-display reason the confirmation failed, as worded by the server
  /// (e.g. the issuer decline mapped to an actionable sentence). Null when the
  /// server sent nothing usable — callers fall back to their generic copy.
  final String? message;

  /// The confirm never reached a verdict (timeout / no connection), so the
  /// charge may have succeeded server-side. Not the same as a declined payment.
  final bool outcomeUnknown;

  const ConfirmPaymentResultEntity({
    required this.success,
    this.transactionId,
    this.paidAt,
    this.eventRequestId,
    this.tripRequestId,
    this.subscriptionPurchaseId,
    this.offerBookingId,
    this.message,
    this.outcomeUnknown = false,
  });

  @override
  List<Object?> get props => [
        success,
        transactionId,
        paidAt,
        eventRequestId,
        tripRequestId,
        subscriptionPurchaseId,
        offerBookingId,
        message,
        outcomeUnknown,
      ];
}
