import '../../../../core/utils/api_json.dart';

class GiftQuoteModel {
  final String giftType;
  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final String currency;
  final int claimExpiryDays;
  final String productTitle;
  final String branchName;
  final bool recipientPhoneValid;
  final bool selfGift;

  const GiftQuoteModel({
    required this.giftType,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.currency,
    required this.claimExpiryDays,
    required this.productTitle,
    required this.branchName,
    required this.recipientPhoneValid,
    required this.selfGift,
  });

  factory GiftQuoteModel.fromJson(Map<String, dynamic> json) {
    return GiftQuoteModel(
      giftType: json['giftType']?.toString() ?? 'offer',
      subtotal: toDouble(json['subtotal']) ?? 0,
      discount: toDouble(json['discount']) ?? 0,
      tax: toDouble(json['tax']) ?? 0,
      total: toDouble(json['total']) ?? 0,
      currency: json['currency']?.toString() ?? 'SAR',
      claimExpiryDays: toInt(json['claimExpiryDays']) ?? 30,
      productTitle: json['productTitle']?.toString() ?? '',
      branchName: json['branchName']?.toString() ?? '',
      recipientPhoneValid: json['recipientPhoneValid'] != false,
      selfGift: json['selfGift'] == true,
    );
  }
}

class GiftOrderCreationResultModel {
  final String id;
  final String giftType;
  final String giftStatus;
  final String paymentStatus;
  final double total;
  final String currency;
  final DateTime? claimExpiresAt;
  final String? claimToken;
  final String? claimUrl;

  const GiftOrderCreationResultModel({
    required this.id,
    required this.giftType,
    required this.giftStatus,
    required this.paymentStatus,
    required this.total,
    required this.currency,
    this.claimExpiresAt,
    this.claimToken,
    this.claimUrl,
  });

  factory GiftOrderCreationResultModel.fromJson(Map<String, dynamic> json) {
    return GiftOrderCreationResultModel(
      id: json['id']?.toString() ?? '',
      giftType: json['giftType']?.toString() ?? 'offer',
      giftStatus: json['giftStatus']?.toString() ?? 'pending_claim',
      paymentStatus: json['paymentStatus']?.toString() ?? 'pending',
      total: toDouble(json['total']) ?? 0,
      currency: json['currency']?.toString() ?? 'SAR',
      claimExpiresAt: parseDate(json['claimExpiresAt']),
      claimToken: json['claimToken']?.toString(),
      claimUrl: json['claimUrl']?.toString(),
    );
  }
}

class GiftOrderSummaryModel {
  final String id;
  final String giftType;
  final String sourceProductTitle;
  final String branchName;
  final String? recipientPhone;
  final String? recipientPhoneMasked;
  final String? senderDisplayName;
  final String? giftMessage;
  final double total;
  final String currency;
  final String paymentStatus;
  final String giftStatus;
  final String? claimStatus;
  final String? whatsappMessageStatus;
  final DateTime? whatsappSentAt;
  final String? claimUrl;
  final String? claimedByDisplayName;
  final DateTime? claimExpiresAt;
  final DateTime? claimedAt;
  final bool claimable;
  final String? finalAssetType;
  final String? finalAssetId;
  final DateTime? createdAt;

  const GiftOrderSummaryModel({
    required this.id,
    required this.giftType,
    required this.sourceProductTitle,
    required this.branchName,
    this.recipientPhone,
    this.recipientPhoneMasked,
    this.senderDisplayName,
    this.giftMessage,
    required this.total,
    required this.currency,
    required this.paymentStatus,
    required this.giftStatus,
    this.claimStatus,
    this.whatsappMessageStatus,
    this.whatsappSentAt,
    this.claimUrl,
    this.claimedByDisplayName,
    this.claimExpiresAt,
    this.claimedAt,
    required this.claimable,
    this.finalAssetType,
    this.finalAssetId,
    this.createdAt,
  });

  factory GiftOrderSummaryModel.fromJson(Map<String, dynamic> json) {
    return GiftOrderSummaryModel(
      id: json['id']?.toString() ?? '',
      giftType: json['giftType']?.toString() ?? 'offer',
      sourceProductTitle: json['sourceProductTitle']?.toString() ?? '',
      branchName: json['branchName']?.toString() ?? '',
      recipientPhone: json['recipientPhone']?.toString(),
      recipientPhoneMasked: json['recipientPhoneMasked']?.toString(),
      senderDisplayName: json['senderDisplayName']?.toString(),
      giftMessage: json['giftMessage']?.toString(),
      total: toDouble(json['total']) ?? 0,
      currency: json['currency']?.toString() ?? 'SAR',
      paymentStatus: json['paymentStatus']?.toString() ?? 'pending',
      giftStatus: json['giftStatus']?.toString() ?? 'pending_claim',
      claimStatus: json['claimStatus']?.toString(),
      whatsappMessageStatus: json['whatsappMessageStatus']?.toString(),
      whatsappSentAt: parseDate(json['whatsappSentAt']),
      claimUrl: json['claimUrl']?.toString(),
      claimedByDisplayName: json['claimedByDisplayName']?.toString(),
      claimExpiresAt: parseDate(json['claimExpiresAt']),
      claimedAt: parseDate(json['claimedAt']),
      claimable: json['claimable'] == true,
      finalAssetType: json['finalAssetType']?.toString(),
      finalAssetId: json['finalAssetId']?.toString(),
      createdAt: parseDate(json['createdAt']),
    );
  }
}

class GiftClaimResultModel {
  final String id;
  final String giftStatus;
  final DateTime? claimedAt;
  final String? finalAssetType;
  final String? finalAssetId;

  const GiftClaimResultModel({
    required this.id,
    required this.giftStatus,
    this.claimedAt,
    this.finalAssetType,
    this.finalAssetId,
  });

  factory GiftClaimResultModel.fromJson(Map<String, dynamic> json) {
    final finalAsset = asJsonMap(json['finalAsset']);
    return GiftClaimResultModel(
      id: json['id']?.toString() ?? '',
      giftStatus: json['giftStatus']?.toString() ?? 'claimed',
      claimedAt: parseDate(json['claimedAt']),
      finalAssetType: finalAsset['type']?.toString(),
      finalAssetId: finalAsset['id']?.toString(),
    );
  }
}

class GiftOrderDetailsModel {
  final String id;
  final String giftType;
  final String branchName;
  final String sourceProductTitle;
  final Map<String, dynamic>? sourceProductSnapshot;
  final String? giftMessage;
  final double total;
  final String currency;
  final String paymentStatus;
  final String giftStatus;
  final String? claimStatus;
  final DateTime? claimExpiresAt;
  final String? whatsappMessageStatus;
  final DateTime? whatsappSentAt;
  final String? claimUrl;
  final String? claimedByDisplayName;
  final DateTime? claimedAt;
  final String? finalAssetType;
  final String? finalAssetId;
  final DateTime? createdAt;
  final String viewerRole;
  final String? senderDisplayName;
  final String? recipientPhone;
  final String? recipientPhoneMasked;

  const GiftOrderDetailsModel({
    required this.id,
    required this.giftType,
    required this.branchName,
    required this.sourceProductTitle,
    this.sourceProductSnapshot,
    this.giftMessage,
    required this.total,
    required this.currency,
    required this.paymentStatus,
    required this.giftStatus,
    this.claimStatus,
    this.claimExpiresAt,
    this.whatsappMessageStatus,
    this.whatsappSentAt,
    this.claimUrl,
    this.claimedByDisplayName,
    this.claimedAt,
    this.finalAssetType,
    this.finalAssetId,
    this.createdAt,
    required this.viewerRole,
    this.senderDisplayName,
    this.recipientPhone,
    this.recipientPhoneMasked,
  });

  bool get claimable =>
      viewerRole == 'recipient' &&
      giftStatus == 'pending_claim' &&
      paymentStatus == 'paid';

  factory GiftOrderDetailsModel.fromJson(Map<String, dynamic> json) {
    return GiftOrderDetailsModel(
      id: json['id']?.toString() ?? '',
      giftType: json['giftType']?.toString() ?? 'offer',
      branchName: json['branchName']?.toString() ?? '',
      sourceProductTitle: json['sourceProductTitle']?.toString() ?? '',
      sourceProductSnapshot: asJsonMap(json['sourceProductSnapshot']),
      giftMessage: json['giftMessage']?.toString(),
      total: toDouble(json['total']) ?? 0,
      currency: json['currency']?.toString() ?? 'SAR',
      paymentStatus: json['paymentStatus']?.toString() ?? 'pending',
      giftStatus: json['giftStatus']?.toString() ?? 'pending_claim',
      claimStatus: json['claimStatus']?.toString(),
      claimExpiresAt: parseDate(json['claimExpiresAt']),
      whatsappMessageStatus: json['whatsappMessageStatus']?.toString(),
      whatsappSentAt: parseDate(json['whatsappSentAt']),
      claimUrl: json['claimUrl']?.toString(),
      claimedByDisplayName: json['claimedByDisplayName']?.toString(),
      claimedAt: parseDate(json['claimedAt']),
      finalAssetType: json['finalAssetType']?.toString(),
      finalAssetId: json['finalAssetId']?.toString(),
      createdAt: parseDate(json['createdAt']),
      viewerRole: json['viewerRole']?.toString() ?? 'recipient',
      senderDisplayName: json['senderDisplayName']?.toString(),
      recipientPhone: json['recipientPhone']?.toString(),
      recipientPhoneMasked: json['recipientPhoneMasked']?.toString(),
    );
  }
}

class GiftClaimPreviewModel {
  final String giftOrderId;
  final String giftType;
  final String branchId;
  final String branchName;
  final String sourceProductTitle;
  final String? senderDisplayName;
  final String? giftMessage;
  final String status;
  final String paymentStatus;
  final bool claimable;
  final DateTime? claimExpiresAt;
  final String? finalAssetType;
  final String? finalAssetId;

  const GiftClaimPreviewModel({
    required this.giftOrderId,
    required this.giftType,
    required this.branchId,
    required this.branchName,
    required this.sourceProductTitle,
    this.senderDisplayName,
    this.giftMessage,
    required this.status,
    required this.paymentStatus,
    required this.claimable,
    this.claimExpiresAt,
    this.finalAssetType,
    this.finalAssetId,
  });

  factory GiftClaimPreviewModel.fromJson(Map<String, dynamic> json) {
    return GiftClaimPreviewModel(
      giftOrderId: json['giftOrderId']?.toString() ?? '',
      giftType: json['giftType']?.toString() ?? 'offer',
      branchId: json['branchId']?.toString() ?? '',
      branchName: json['branchName']?.toString() ?? '',
      sourceProductTitle: json['sourceProductTitle']?.toString() ?? '',
      senderDisplayName: json['senderDisplayName']?.toString(),
      giftMessage: json['giftMessage']?.toString(),
      status: json['status']?.toString() ?? 'pending_claim',
      paymentStatus: json['paymentStatus']?.toString() ?? 'pending',
      claimable: json['claimable'] == true,
      claimExpiresAt: parseDate(json['claimExpiresAt']),
      finalAssetType: json['finalAssetType']?.toString(),
      finalAssetId: json['finalAssetId']?.toString(),
    );
  }
}

class GiftInvitePayloadModel {
  final String id;
  final String whatsappMessageStatus;
  final DateTime? whatsappSentAt;
  final String deliveryMethod;

  const GiftInvitePayloadModel({
    required this.id,
    required this.whatsappMessageStatus,
    this.whatsappSentAt,
    required this.deliveryMethod,
  });

  factory GiftInvitePayloadModel.fromJson(Map<String, dynamic> json) {
    return GiftInvitePayloadModel(
      id: json['id']?.toString() ?? '',
      whatsappMessageStatus: json['whatsappMessageStatus']?.toString() ?? '',
      whatsappSentAt: parseDate(json['whatsappSentAt']),
      deliveryMethod:
          json['deliveryMethod']?.toString() ?? 'server_whatsapp_template',
    );
  }
}
