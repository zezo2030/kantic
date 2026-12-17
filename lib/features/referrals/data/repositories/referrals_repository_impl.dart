import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/referral_entity.dart';
import '../../domain/repositories/referrals_repository.dart';
import '../datasources/referrals_remote_datasource.dart';

class ReferralsRepositoryImpl implements ReferralsRepository {
  final ReferralsRemoteDataSource remote;

  ReferralsRepositoryImpl({required this.remote});

  @override
  Future<Either<Failure, ReferralCodeEntity>> getMyCode() async {
    try {
      final model = await remote.getMyCode();
      return Right(model.toEntity());
    } catch (e) {
      return Left(
        ServerFailure(message: e.toString().replaceFirst('Exception: ', '')),
      );
    }
  }

  @override
  Future<Either<Failure, ReferralAttributionResult>> attribute({
    required String code,
  }) async {
    try {
      final model = await remote.attribute(code: code);
      return Right(model.toEntity());
    } catch (e) {
      return Left(
        ServerFailure(message: e.toString().replaceFirst('Exception: ', '')),
      );
    }
  }
}
