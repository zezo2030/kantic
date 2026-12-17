import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class ResendGiftInviteUseCase {
  final GiftOrdersRepository repository;

  ResendGiftInviteUseCase(this.repository);

  Future<GiftInvitePayloadModel> call(String giftOrderId) =>
      repository.resendInvite(giftOrderId);
}
