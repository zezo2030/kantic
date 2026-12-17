import '../../data/models/support_ticket_model.dart';

abstract class SupportState {
  const SupportState();
}

class SupportInitial extends SupportState {
  const SupportInitial();
}

class SupportLoading extends SupportState {
  const SupportLoading();
}

class SupportListLoaded extends SupportState {
  const SupportListLoaded({
    required this.tickets,
    required this.page,
    required this.totalPages,
    this.isLoadingMore = false,
  });

  final List<SupportTicketModel> tickets;
  final int page;
  final int totalPages;
  final bool isLoadingMore;

  bool get hasMore => page < totalPages;

  SupportListLoaded copyWith({
    List<SupportTicketModel>? tickets,
    int? page,
    int? totalPages,
    bool? isLoadingMore,
  }) {
    return SupportListLoaded(
      tickets: tickets ?? this.tickets,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class SupportError extends SupportState {
  const SupportError(this.message);
  final String message;
}

class SupportCreating extends SupportState {
  const SupportCreating();
}

class SupportCreated extends SupportState {
  const SupportCreated(this.ticket);
  final SupportTicketModel ticket;
}

class SupportDetailLoading extends SupportState {
  const SupportDetailLoading();
}

class SupportDetailLoaded extends SupportState {
  const SupportDetailLoaded({required this.ticket, this.isReplying = false});

  final SupportTicketModel ticket;
  final bool isReplying;

  SupportDetailLoaded copyWith({SupportTicketModel? ticket, bool? isReplying}) {
    return SupportDetailLoaded(
      ticket: ticket ?? this.ticket,
      isReplying: isReplying ?? this.isReplying,
    );
  }
}

class SupportDetailError extends SupportState {
  const SupportDetailError(this.message);
  final String message;
}
