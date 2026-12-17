import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/user_error_message.dart';

import '../../data/models/gift_order_models.dart';
import '../../domain/usecases/cancel_gift_usecase.dart';
import '../../domain/usecases/claim_gift_usecase.dart';
import '../../domain/usecases/get_received_gifts_usecase.dart';
import '../../domain/usecases/get_sent_gifts_usecase.dart';
import '../../domain/usecases/resend_gift_invite_usecase.dart';

abstract class MyGiftsState extends Equatable {
  const MyGiftsState();

  @override
  List<Object?> get props => [];
}

class MyGiftsLoading extends MyGiftsState {
  const MyGiftsLoading();
}

class MyGiftsLoaded extends MyGiftsState {
  final List<GiftOrderSummaryModel> sentItems;
  final List<GiftOrderSummaryModel> receivedItems;

  const MyGiftsLoaded({
    required this.sentItems,
    required this.receivedItems,
  });

  @override
  List<Object?> get props => [sentItems, receivedItems];
}

class MyGiftsError extends MyGiftsState {
  final String message;

  const MyGiftsError(this.message);

  @override
  List<Object?> get props => [message];
}

class MyGiftsActionSuccess extends MyGiftsState {
  final String message;
  final List<GiftOrderSummaryModel> sentItems;
  final List<GiftOrderSummaryModel> receivedItems;
  final GiftClaimResultModel? claimResult;

  const MyGiftsActionSuccess({
    required this.message,
    required this.sentItems,
    required this.receivedItems,
    this.claimResult,
  });

  @override
  List<Object?> get props => [message, sentItems, receivedItems, claimResult];
}

class MyGiftsCubit extends Cubit<MyGiftsState> {
  final GetSentGiftsUseCase getSentGiftsUseCase;
  final GetReceivedGiftsUseCase getReceivedGiftsUseCase;
  final ClaimGiftUseCase claimGiftUseCase;
  final ResendGiftInviteUseCase resendGiftInviteUseCase;
  final CancelGiftUseCase cancelGiftUseCase;

  MyGiftsCubit({
    required this.getSentGiftsUseCase,
    required this.getReceivedGiftsUseCase,
    required this.claimGiftUseCase,
    required this.resendGiftInviteUseCase,
    required this.cancelGiftUseCase,
  }) : super(const MyGiftsLoading());

  Future<void> loadAll() async {
    emit(const MyGiftsLoading());
    try {
      final sent = await getSentGiftsUseCase();
      final received = await getReceivedGiftsUseCase();
      emit(
        MyGiftsLoaded(
          sentItems: sent.items,
          receivedItems: received.items,
        ),
      );
    } catch (e) {
      emit(MyGiftsError(userErrorMessage(e)));
    }
  }

  Future<void> claimGift(String giftOrderId) async {
    final snapshot = _currentSnapshot;
    if (snapshot == null) return;
    try {
      final result = await claimGiftUseCase(giftOrderId);
      final sent = await getSentGiftsUseCase();
      final received = await getReceivedGiftsUseCase();
      emit(
        MyGiftsActionSuccess(
          message: 'gift_claimed_successfully',
          sentItems: sent.items,
          receivedItems: received.items,
          claimResult: result,
        ),
      );
    } catch (e) {
      emit(MyGiftsError(userErrorMessage(e)));
      emit(snapshot);
    }
  }

  Future<void> resendInvite(String giftOrderId) async {
    final snapshot = _currentSnapshot;
    if (snapshot == null) return;
    try {
      await resendGiftInviteUseCase(giftOrderId);
      final sent = await getSentGiftsUseCase();
      emit(
        MyGiftsActionSuccess(
          message: 'gift_invite_rescheduled',
          sentItems: sent.items,
          receivedItems: snapshot.receivedItems,
        ),
      );
    } catch (e) {
      emit(MyGiftsError(userErrorMessage(e)));
      emit(snapshot);
    }
  }

  Future<void> cancelGift(String giftOrderId) async {
    final snapshot = _currentSnapshot;
    if (snapshot == null) return;
    try {
      await cancelGiftUseCase(giftOrderId);
      final sent = await getSentGiftsUseCase();
      emit(
        MyGiftsActionSuccess(
          message: 'gift_cancelled_successfully',
          sentItems: sent.items,
          receivedItems: snapshot.receivedItems,
        ),
      );
    } catch (e) {
      emit(MyGiftsError(userErrorMessage(e)));
      emit(snapshot);
    }
  }

  MyGiftsLoaded? get _currentSnapshot {
    final current = state;
    if (current is MyGiftsLoaded) return current;
    if (current is MyGiftsActionSuccess) {
      return MyGiftsLoaded(
        sentItems: current.sentItems,
        receivedItems: current.receivedItems,
      );
    }
    return null;
  }
}
