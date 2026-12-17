import 'package:get_it/get_it.dart';

import '../data/datasources/support_remote_datasource.dart';
import '../data/repositories/support_repository_impl.dart';
import '../domain/repositories/support_repository.dart';
import '../presentation/cubit/support_cubit.dart';

final GetIt sl = GetIt.instance;

void initSupportInjection() {
  sl.registerLazySingleton<SupportRemoteDataSource>(
    () => SupportRemoteDataSourceImpl(dio: sl()),
  );

  sl.registerLazySingleton<SupportRepository>(
    () => SupportRepositoryImpl(remoteDataSource: sl()),
  );

  sl.registerFactory(() => SupportCubit(repository: sl()));
}
