import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class GetReceivedGiftsUseCase {
  final GiftOrdersRepository repository;

  GetReceivedGiftsUseCase(this.repository);

  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> call({
    int page = 1,
    int limit = 20,
  }) {
    return repository.getReceived(page: page, limit: limit);
  }
}
