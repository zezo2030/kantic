import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/referral_entity.dart';
import '../repositories/referrals_repository.dart';

class AttributeReferralUseCase {
  final ReferralsRepository repository;

  AttributeReferralUseCase(this.repository);

  Future<Either<Failure, ReferralAttributionResult>> call({
    required String code,
  }) {
    return repository.attribute(code: code);
  }
}
