import '../entities/payment_entities.dart';
import '../repositories/payment_repository.dart';

class ConfirmPaymentUseCase {
  final PaymentRepository repository;

  ConfirmPaymentUseCase({required this.repository});

  Future<ConfirmPaymentResultEntity> call({
    String? bookingId,
    String? eventRequestId,
    String? tripRequestId,
    String? subscriptionPurchaseId,
    String? offerBookingId,
    String? giftOrderId,
    required String paymentId,
    String? chargeId,
    String? provider,
  }) {
    return repository.confirm(
      bookingId: bookingId,
      eventRequestId: eventRequestId,
      tripRequestId: tripRequestId,
      subscriptionPurchaseId: subscriptionPurchaseId,
      offerBookingId: offerBookingId,
      giftOrderId: giftOrderId,
      paymentId: paymentId,
      chargeId: chargeId,
      provider: provider,
    );
  }
}
