import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/referral_entity.dart';

abstract class ReferralsRepository {
  Future<Either<Failure, ReferralCodeEntity>> getMyCode();
  Future<Either<Failure, ReferralAttributionResult>> attribute({
    required String code,
  });
}
