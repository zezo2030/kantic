import 'package:get_it/get_it.dart';

import '../../../core/network/dio_client.dart';
import '../data/datasources/gift_orders_remote_datasource.dart';
import '../data/repositories/gift_orders_repository_impl.dart';
import '../domain/repositories/gift_orders_repository.dart';
import '../domain/usecases/cancel_gift_usecase.dart';
import '../domain/usecases/claim_gift_usecase.dart';
import '../domain/usecases/create_gift_order_usecase.dart';
import '../domain/usecases/get_gift_quote_usecase.dart';
import '../domain/usecases/get_received_gifts_usecase.dart';
import '../domain/usecases/get_sent_gifts_usecase.dart';
import '../domain/usecases/resend_gift_invite_usecase.dart';
import '../presentation/cubit/gift_checkout_cubit.dart';
import '../presentation/cubit/my_gifts_cubit.dart';

void initGiftOrders() {
  final sl = GetIt.instance;

  sl.registerLazySingleton<GiftOrdersRemoteDataSource>(
    () => GiftOrdersRemoteDataSourceImpl(dio: DioClient.instance),
  );

  sl.registerLazySingleton<GiftOrdersRepository>(
    () => GiftOrdersRepositoryImpl(remote: sl()),
  );

  sl.registerLazySingleton(() => GetGiftQuoteUseCase(sl()));
  sl.registerLazySingleton(() => CreateGiftOrderUseCase(sl()));
  sl.registerLazySingleton(() => GetSentGiftsUseCase(sl()));
  sl.registerLazySingleton(() => GetReceivedGiftsUseCase(sl()));
  sl.registerLazySingleton(() => ClaimGiftUseCase(sl()));
  sl.registerLazySingleton(() => ResendGiftInviteUseCase(sl()));
  sl.registerLazySingleton(() => CancelGiftUseCase(sl()));

  sl.registerFactory(
    () => GiftCheckoutCubit(
      getQuoteUseCase: sl(),
      createGiftOrderUseCase: sl(),
    ),
  );
  sl.registerFactory(
    () => MyGiftsCubit(
      getSentGiftsUseCase: sl(),
      getReceivedGiftsUseCase: sl(),
      claimGiftUseCase: sl(),
      resendGiftInviteUseCase: sl(),
      cancelGiftUseCase: sl(),
    ),
  );
}
