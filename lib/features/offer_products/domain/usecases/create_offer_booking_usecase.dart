import '../repositories/offer_products_repository.dart';

class CreateOfferBookingUseCase {
  final OfferProductsRepository repository;

  CreateOfferBookingUseCase(this.repository);

  Future<Map<String, dynamic>> call({
    required String offerProductId,
    int quantity = 1,
    List<Map<String, dynamic>>? addOns,
    String? contactPhone,
    required bool acceptedTerms,
    String? couponCode,
  }) =>
      repository.createBooking(
        offerProductId: offerProductId,
        quantity: quantity,
        addOns: addOns,
        contactPhone: contactPhone,
        acceptedTerms: acceptedTerms,
        couponCode: couponCode,
      );
}
