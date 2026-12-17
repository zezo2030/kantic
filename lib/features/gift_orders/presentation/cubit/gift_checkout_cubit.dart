import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/user_error_message.dart';

import '../../data/models/gift_order_models.dart';
import '../../domain/usecases/create_gift_order_usecase.dart';
import '../../domain/usecases/get_gift_quote_usecase.dart';

abstract class GiftCheckoutState extends Equatable {
  const GiftCheckoutState();

  @override
  List<Object?> get props => [];
}

class GiftCheckoutInitial extends GiftCheckoutState {
  const GiftCheckoutInitial();
}

class GiftCheckoutLoading extends GiftCheckoutState {
  const GiftCheckoutLoading();
}

class GiftCheckoutQuoteReady extends GiftCheckoutState {
  final GiftQuoteModel quote;

  const GiftCheckoutQuoteReady(this.quote);

  @override
  List<Object?> get props => [quote];
}

class GiftCheckoutOrderCreated extends GiftCheckoutState {
  final GiftOrderCreationResultModel order;

  const GiftCheckoutOrderCreated(this.order);

  @override
  List<Object?> get props => [order];
}

class GiftCheckoutError extends GiftCheckoutState {
  final String message;

  const GiftCheckoutError(this.message);

  @override
  List<Object?> get props => [message];
}

class GiftCheckoutCubit extends Cubit<GiftCheckoutState> {
  final GetGiftQuoteUseCase getQuoteUseCase;
  final CreateGiftOrderUseCase createGiftOrderUseCase;

  GiftCheckoutCubit({
    required this.getQuoteUseCase,
    required this.createGiftOrderUseCase,
  }) : super(const GiftCheckoutInitial());

  Future<void> fetchQuote({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    String? couponCode,
  }) async {
    emit(const GiftCheckoutLoading());
    try {
      final quote = await getQuoteUseCase(
        giftType: giftType,
        sourceProductId: sourceProductId,
        branchId: branchId,
        recipientPhone: recipientPhone,
        additionalRecipientPhones: additionalRecipientPhones,
        showSenderInfo: showSenderInfo,
        giftMessage: giftMessage,
        couponCode: couponCode,
      );
      emit(GiftCheckoutQuoteReady(quote));
    } catch (e) {
      emit(GiftCheckoutError(userErrorMessage(e)));
    }
  }

  Future<void> createOrder({
    required String giftType,
    required String sourceProductId,
    required String branchId,
    required String recipientPhone,
    List<String> additionalRecipientPhones = const [],
    required bool showSenderInfo,
    String? giftMessage,
    required String paymentMethod,
    String? holderName,
    String? holderImageUrl,
    String? couponCode,
  }) async {
    emit(const GiftCheckoutLoading());
    try {
      final order = await createGiftOrderUseCase(
        giftType: giftType,
        sourceProductId: sourceProductId,
        branchId: branchId,
        recipientPhone: recipientPhone,
        additionalRecipientPhones: additionalRecipientPhones,
        showSenderInfo: showSenderInfo,
        giftMessage: giftMessage,
        paymentMethod: paymentMethod,
        holderName: holderName,
        holderImageUrl: holderImageUrl,
        couponCode: couponCode,
      );
      emit(GiftCheckoutOrderCreated(order));
    } catch (e) {
      emit(GiftCheckoutError(userErrorMessage(e)));
    }
  }
}
