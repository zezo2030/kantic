import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/referral_entity.dart';
import '../repositories/referrals_repository.dart';

class GetMyReferralCodeUseCase {
  final ReferralsRepository repository;

  GetMyReferralCodeUseCase(this.repository);

  Future<Either<Failure, ReferralCodeEntity>> call() {
    return repository.getMyCode();
  }
}
