import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/attribute_referral_usecase.dart';
import '../../domain/usecases/get_my_referral_code_usecase.dart';
import 'referrals_state.dart';

class ReferralsCubit extends Cubit<ReferralsState> {
  final GetMyReferralCodeUseCase getMyReferralCodeUseCase;
  final AttributeReferralUseCase attributeReferralUseCase;

  ReferralsCubit({
    required this.getMyReferralCodeUseCase,
    required this.attributeReferralUseCase,
  }) : super(ReferralsInitial());

  Future<void> loadMyCode() async {
    emit(ReferralsLoading());
    final result = await getMyReferralCodeUseCase();
    result.fold(
      (failure) => emit(ReferralsError(failure.message)),
      (code) => emit(ReferralsLoaded(myCode: code)),
    );
  }

  Future<void> attribute(String code) async {
    final current = state;
    if (current is! ReferralsLoaded || current.attributing) return;

    final trimmed = code.trim();
    if (trimmed.isEmpty) return;

    emit(current.copyWith(attributing: true));

    final result = await attributeReferralUseCase(code: trimmed);

    result.fold(
      (failure) {
        emit(ReferralAttributeFailure(failure.message));
        emit(current.copyWith(attributing: false));
      },
      (attribution) {
        emit(ReferralAttributeSuccess(attribution.rewardPoints));
        emit(current.copyWith(attributing: false, referralUsed: true));
      },
    );
  }
}
