import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/support_ticket_model.dart';
import '../../domain/repositories/support_repository.dart';
import 'support_state.dart';

class SupportCubit extends Cubit<SupportState> {
  SupportCubit({required this.repository}) : super(const SupportInitial());

  final SupportRepository repository;

  static const int _pageSize = 10;

  Future<void> loadTickets({bool refresh = false}) async {
    if (state is SupportLoading) return;
    if (!refresh && state is SupportListLoaded) return;

    emit(const SupportLoading());
    try {
      final result = await repository.list(page: 1, limit: _pageSize);
      emit(SupportListLoaded(
        tickets: result.items,
        page: result.page,
        totalPages: result.totalPages,
      ));
    } catch (e) {
      emit(SupportError(e.toString()));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! SupportListLoaded) return;
    if (current.isLoadingMore || !current.hasMore) return;

    emit(current.copyWith(isLoadingMore: true));
    try {
      final nextPage = current.page + 1;
      final result = await repository.list(page: nextPage, limit: _pageSize);
      emit(SupportListLoaded(
        tickets: [...current.tickets, ...result.items],
        page: result.page,
        totalPages: result.totalPages,
      ));
    } catch (e) {
      emit(current.copyWith(isLoadingMore: false));
    }
  }

  Future<SupportTicketModel?> createTicket({
    required String subject,
    required String description,
    required TicketCategory category,
    TicketPriority priority = TicketPriority.medium,
  }) async {
    emit(const SupportCreating());
    try {
      final ticket = await repository.create(
        subject: subject,
        description: description,
        category: category,
        priority: priority,
      );
      emit(SupportCreated(ticket));
      // Refresh list silently after creation so it appears on top.
      await loadTickets(refresh: true);
      return ticket;
    } catch (e) {
      emit(SupportError(e.toString()));
      return null;
    }
  }

  Future<void> loadTicketDetail(String id) async {
    emit(const SupportDetailLoading());
    try {
      final ticket = await repository.get(id);
      emit(SupportDetailLoaded(ticket: ticket));
    } catch (e) {
      emit(SupportDetailError(e.toString()));
    }
  }

  Future<void> refreshTicketDetail(String id) async {
    try {
      final ticket = await repository.get(id);
      if (state is SupportDetailLoaded) {
        emit((state as SupportDetailLoaded).copyWith(ticket: ticket));
      } else {
        emit(SupportDetailLoaded(ticket: ticket));
      }
    } catch (_) {
      // keep previous state silently
    }
  }

  Future<bool> reply(String ticketId, String message) async {
    final current = state;
    if (current is! SupportDetailLoaded) return false;
    if (message.trim().isEmpty) return false;

    emit(current.copyWith(isReplying: true));
    try {
      await repository.reply(ticketId, message.trim());
      await refreshTicketDetail(ticketId);
      final after = state;
      if (after is SupportDetailLoaded) {
        emit(after.copyWith(isReplying: false));
      }
      return true;
    } catch (e) {
      emit(current.copyWith(isReplying: false));
      return false;
    }
  }
}
