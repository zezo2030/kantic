import 'package:equatable/equatable.dart';

class ReferralCodeEntity extends Equatable {
  final String code;
  final bool isActive;

  const ReferralCodeEntity({required this.code, required this.isActive});

  @override
  List<Object> get props => [code, isActive];
}

class ReferralAttributionResult extends Equatable {
  final bool attributed;
  final int rewardPoints;

  const ReferralAttributionResult({
    required this.attributed,
    required this.rewardPoints,
  });

  @override
  List<Object> get props => [attributed, rewardPoints];
}
