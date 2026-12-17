import '../../data/models/gift_order_models.dart';
import '../repositories/gift_orders_repository.dart';

class GetSentGiftsUseCase {
  final GiftOrdersRepository repository;

  GetSentGiftsUseCase(this.repository);

  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> call({
    int page = 1,
    int limit = 20,
  }) {
    return repository.getSent(page: page, limit: limit);
  }
}
