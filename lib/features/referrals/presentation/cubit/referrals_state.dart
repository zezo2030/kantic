import '../../domain/entities/referral_entity.dart';

abstract class ReferralsState {}

class ReferralsInitial extends ReferralsState {}

class ReferralsLoading extends ReferralsState {}

class ReferralsError extends ReferralsState {
  final String message;

  ReferralsError(this.message);
}

class ReferralsLoaded extends ReferralsState {
  final ReferralCodeEntity myCode;

  /// True while an attribution request is in flight.
  final bool attributing;

  /// True once the user has successfully redeemed a referral code.
  final bool referralUsed;

  ReferralsLoaded({
    required this.myCode,
    this.attributing = false,
    this.referralUsed = false,
  });

  ReferralsLoaded copyWith({bool? attributing, bool? referralUsed}) {
    return ReferralsLoaded(
      myCode: myCode,
      attributing: attributing ?? this.attributing,
      referralUsed: referralUsed ?? this.referralUsed,
    );
  }
}

/// Transient state emitted right after a successful attribution so the UI
/// can surface a confirmation. Always followed by an updated [ReferralsLoaded].
class ReferralAttributeSuccess extends ReferralsState {
  final int rewardPoints;

  ReferralAttributeSuccess(this.rewardPoints);
}

/// Transient state emitted when an attribution attempt fails.
class ReferralAttributeFailure extends ReferralsState {
  final String message;

  ReferralAttributeFailure(this.message);
}
