import '../repositories/gift_orders_repository.dart';

class CancelGiftUseCase {
  final GiftOrdersRepository repository;

  CancelGiftUseCase(this.repository);

  Future<void> call(String giftOrderId, {String? reason}) {
    return repository.cancelGift(giftOrderId, reason: reason);
  }
}
