import '../../../../core/utils/api_json.dart';
import '../../domain/repositories/gift_orders_repository.dart';
import '../datasources/gift_orders_remote_datasource.dart';
import '../models/gift_order_models.dart';

class GiftOrdersRepositoryImpl implements GiftOrdersRepository {
  final GiftOrdersRemoteDataSource remote;

  GiftOrdersRepositoryImpl({required this.remote});

  @override
  Future<GiftQuoteModel> quote({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    String? couponCode,
  }) {
    return remote.quote(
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

  @override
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
  }) {
    return remote.createOrder(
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

  @override
  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> getSent({
    int page = 1,
    int limit = 20,
  }) async {
    final data = await remote.getSent(page: page, limit: limit);
    final raw = data['items'] ?? [];
    final items = raw is List
        ? raw.map((e) => GiftOrderSummaryModel.fromJson(asJsonMap(e))).toList()
        : <GiftOrderSummaryModel>[];
    return (
      items: items,
      total: toInt(data['total']) ?? items.length,
      page: toInt(data['page']) ?? page,
      totalPages: toInt(data['totalPages']) ?? 1,
    );
  }

  @override
  Future<({
    List<GiftOrderSummaryModel> items,
    int total,
    int page,
    int totalPages,
  })> getReceived({
    int page = 1,
    int limit = 20,
  }) async {
    final data = await remote.getReceived(page: page, limit: limit);
    final raw = data['items'] ?? [];
    final items = raw is List
        ? raw.map((e) => GiftOrderSummaryModel.fromJson(asJsonMap(e))).toList()
        : <GiftOrderSummaryModel>[];
    return (
      items: items,
      total: toInt(data['total']) ?? items.length,
      page: toInt(data['page']) ?? page,
      totalPages: toInt(data['totalPages']) ?? 1,
    );
  }

  @override
  Future<GiftOrderDetailsModel> getDetails(String giftOrderId) {
    return remote.getDetails(giftOrderId);
  }

  @override
  Future<GiftClaimPreviewModel> resolveClaimToken(String token) {
    return remote.resolveClaimToken(token);
  }

  @override
  Future<GiftClaimResultModel> claimGift(String giftOrderId, {String? claimToken}) {
    return remote.claimGift(giftOrderId, claimToken: claimToken);
  }

  @override
  Future<GiftInvitePayloadModel> resendInvite(String giftOrderId) =>
      remote.resendInvite(giftOrderId);

  @override
  Future<void> cancelGift(String giftOrderId, {String? reason}) =>
      remote.cancelGift(giftOrderId, reason: reason);
}
