import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class ClaimGiftUseCase {
  final GiftOrdersRepository repository;

  ClaimGiftUseCase(this.repository);

  Future<GiftClaimResultModel> call(String giftOrderId, {String? claimToken}) {
    return repository.claimGift(giftOrderId, claimToken: claimToken);
  }
}
