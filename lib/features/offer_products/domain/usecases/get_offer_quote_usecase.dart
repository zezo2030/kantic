import '../repositories/offer_products_repository.dart';

class GetOfferQuoteUseCase {
  final OfferProductsRepository repository;

  GetOfferQuoteUseCase(this.repository);

  Future<Map<String, dynamic>> call({
    required String offerProductId,
    int quantity = 1,
    List<Map<String, dynamic>>? addOns,
    String? couponCode,
  }) =>
      repository.getQuote(
        offerProductId: offerProductId,
        quantity: quantity,
        addOns: addOns,
        couponCode: couponCode,
      );
}
