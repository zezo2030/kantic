import '../../data/models/gift_order_models.dart';

abstract class GiftOrdersRepository {
  Future<GiftQuoteModel> quote({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    String? couponCode,
  });

  Future<GiftOrderCreationResultModel> createOrder({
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
  });

  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> getSent({int page, int limit});

  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> getReceived({int page, int limit});

  Future<GiftOrderDetailsModel> getDetails(String giftOrderId);
  Future<GiftClaimPreviewModel> resolveClaimToken(String token);
  Future<GiftClaimResultModel> claimGift(String giftOrderId, {String? claimToken});
  Future<GiftInvitePayloadModel> resendInvite(String giftOrderId);
  Future<void> cancelGift(String giftOrderId, {String? reason});
}
