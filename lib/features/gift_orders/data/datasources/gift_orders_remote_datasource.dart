import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/api_json.dart';
import '../models/gift_order_models.dart';

abstract class GiftOrdersRemoteDataSource {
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

  Future<Map<String, dynamic>> getSent({int page = 1, int limit = 20});
  Future<Map<String, dynamic>> getReceived({int page = 1, int limit = 20});
  Future<GiftOrderDetailsModel> getDetails(String giftOrderId);
  Future<GiftClaimPreviewModel> resolveClaimToken(String token);
  Future<GiftClaimResultModel> claimGift(String giftOrderId, {String? claimToken});
  Future<GiftInvitePayloadModel> resendInvite(String giftOrderId);
  Future<void> cancelGift(String giftOrderId, {String? reason});
}

class GiftOrdersRemoteDataSourceImpl implements GiftOrdersRemoteDataSource {
  final Dio dio;

  GiftOrdersRemoteDataSourceImpl({required this.dio});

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
  }) async {
    final res = await dio.post(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrdersQuoteEndpoint}',
      data: {
        'giftType': giftType,
        'sourceProductId': sourceProductId,
        'branchId': branchId,
        'recipientPhone': recipientPhone,
        if (additionalRecipientPhones.isNotEmpty)
          'additionalRecipientPhones': additionalRecipientPhones,
        'showSenderInfo': showSenderInfo,
        if (giftMessage != null && giftMessage.trim().isNotEmpty)
          'giftMessage': giftMessage.trim(),
        if (couponCode != null && couponCode.isNotEmpty)
          'couponCode': couponCode,
      },
    );
    return GiftQuoteModel.fromJson(unwrapData(res.data));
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
  }) async {
    final res = await dio.post(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrdersEndpoint}',
      data: {
        'giftType': giftType,
        'sourceProductId': sourceProductId,
        'branchId': branchId,
        'recipientPhone': recipientPhone,
        if (additionalRecipientPhones.isNotEmpty)
          'additionalRecipientPhones': additionalRecipientPhones,
        'showSenderInfo': showSenderInfo,
        if (giftMessage != null && giftMessage.trim().isNotEmpty)
          'giftMessage': giftMessage.trim(),
        'paymentMethod': paymentMethod,
        if (holderName != null && holderName.trim().isNotEmpty)
          'holderName': holderName.trim(),
        if (holderImageUrl != null && holderImageUrl.isNotEmpty)
          'holderImageUrl': holderImageUrl,
        if (couponCode != null && couponCode.isNotEmpty)
          'couponCode': couponCode,
      },
    );
    return GiftOrderCreationResultModel.fromJson(unwrapData(res.data));
  }

  @override
  Future<Map<String, dynamic>> getSent({int page = 1, int limit = 20}) async {
    final res = await dio.get(
      '${ApiConstants.baseUrl}${ApiConstants.mySentGiftsEndpoint}',
      queryParameters: {'page': page, 'limit': limit},
    );
    return unwrapData(res.data);
  }

  @override
  Future<Map<String, dynamic>> getReceived({int page = 1, int limit = 20}) async {
    final res = await dio.get(
      '${ApiConstants.baseUrl}${ApiConstants.myReceivedGiftsEndpoint}',
      queryParameters: {'page': page, 'limit': limit},
    );
    return unwrapData(res.data);
  }

  @override
  Future<GiftOrderDetailsModel> getDetails(String giftOrderId) async {
    final res = await dio.get(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrderDetails(giftOrderId)}',
    );
    return GiftOrderDetailsModel.fromJson(unwrapData(res.data));
  }

  @override
  Future<GiftClaimPreviewModel> resolveClaimToken(String token) async {
    final res = await dio.get(
      '${ApiConstants.baseUrl}${ApiConstants.giftResolveClaimEndpoint}',
      queryParameters: {'token': token},
    );
    return GiftClaimPreviewModel.fromJson(unwrapData(res.data));
  }

  @override
  Future<GiftClaimResultModel> claimGift(
    String giftOrderId, {
    String? claimToken,
  }) async {
    final res = await dio.post(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrderClaim(giftOrderId)}',
      data: {
        if (claimToken != null && claimToken.trim().isNotEmpty)
          'claimToken': claimToken.trim(),
      },
    );
    return GiftClaimResultModel.fromJson(unwrapData(res.data));
  }

  @override
  Future<GiftInvitePayloadModel> resendInvite(String giftOrderId) async {
    final res = await dio.post(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrderResendInvite(giftOrderId)}',
    );
    return GiftInvitePayloadModel.fromJson(unwrapData(res.data));
  }

  @override
  Future<void> cancelGift(String giftOrderId, {String? reason}) async {
    await dio.post(
      '${ApiConstants.baseUrl}${ApiConstants.giftOrderCancel(giftOrderId)}',
      data: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }
}
