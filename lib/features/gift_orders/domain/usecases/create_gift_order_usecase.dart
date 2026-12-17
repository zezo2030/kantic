import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class CreateGiftOrderUseCase {
  final GiftOrdersRepository repository;

  CreateGiftOrderUseCase(this.repository);

  Future<GiftOrderCreationResultModel> call({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    required String paymentMethod,
    String? holderName,
    String? holderImageUrl,
    String? couponCode,
  }) {
    return repository.createOrder(
      giftType: giftType,
      sourceProductId: sourceProductId,
      branchId: branchId,
      recipientPhone: recipientPhone,
      additionalRecipientPhones: additionalRecipientPhones,
      showSenderInfo: showSenderInfo,
      giftMessage: giftMessage,
      paymentMethod: paymentMethod,
      holderName: holderName,
      holderImageUrl: holderImageUrl,
      couponCode: couponCode,
    );
  }
}
