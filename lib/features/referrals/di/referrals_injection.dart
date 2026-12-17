import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../data/datasources/referrals_remote_datasource.dart';
import '../data/repositories/referrals_repository_impl.dart';
import '../domain/repositories/referrals_repository.dart';
import '../domain/usecases/attribute_referral_usecase.dart';
import '../domain/usecases/get_my_referral_code_usecase.dart';
import '../presentation/cubit/referrals_cubit.dart';

final GetIt sl = GetIt.instance;

void initReferralsInjection() {
  sl.registerLazySingleton<ReferralsRemoteDataSource>(
    () => ReferralsRemoteDataSourceImpl(dio: sl<Dio>()),
  );

  sl.registerLazySingleton<ReferralsRepository>(
    () => ReferralsRepositoryImpl(remote: sl()),
  );

  sl.registerLazySingleton(() => GetMyReferralCodeUseCase(sl()));
  sl.registerLazySingleton(() => AttributeReferralUseCase(sl()));

  sl.registerFactory(
    () => ReferralsCubit(
      getMyReferralCodeUseCase: sl(),
      attributeReferralUseCase: sl(),
    ),
  );
}
