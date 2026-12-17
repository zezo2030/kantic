import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class GetGiftQuoteUseCase {
  final GiftOrdersRepository repository;

  GetGiftQuoteUseCase(this.repository);

  Future<GiftQuoteModel> call({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    String? couponCode,
  }) {
    return repository.quote(
      giftType: giftType,
      sourceProductId: sourceProductId,
      branchId: branchId,
      recipientPhone: recipientPhone,
      additionalRecipientPhones: additionalRecipientPhones,
      showSenderInfo: showSenderInfo,
      giftMessage: giftMessage,
      couponCode: couponCode,
    );
  }
}
