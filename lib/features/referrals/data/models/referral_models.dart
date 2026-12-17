import '../../domain/entities/referral_entity.dart';

class ReferralCodeModel {
  final String code;
  final bool isActive;

  const ReferralCodeModel({required this.code, required this.isActive});

  factory ReferralCodeModel.fromJson(Map<String, dynamic> json) {
    return ReferralCodeModel(
      code: json['code'] as String? ?? '',
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  ReferralCodeEntity toEntity() =>
      ReferralCodeEntity(code: code, isActive: isActive);
}

class ReferralAttributionModel {
  final bool attributed;
  final int rewardPoints;

  const ReferralAttributionModel({
    required this.attributed,
    required this.rewardPoints,
  });

  factory ReferralAttributionModel.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v) {
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? 0;
      return 0;
    }

    return ReferralAttributionModel(
      attributed: json['attributed'] as bool? ?? false,
      rewardPoints: toInt(json['rewardPoints']),
    );
  }

  ReferralAttributionResult toEntity() => ReferralAttributionResult(
        attributed: attributed,
        rewardPoints: rewardPoints,
      );
}
