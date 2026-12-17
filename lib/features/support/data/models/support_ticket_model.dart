enum TicketStatus {
  open,
  inProgress,
  waitingForCustomer,
  resolved,
  closed;

  static TicketStatus fromString(String? value) {
    switch (value) {
      case 'open':
        return TicketStatus.open;
      case 'in_progress':
        return TicketStatus.inProgress;
      case 'waiting_for_customer':
        return TicketStatus.waitingForCustomer;
      case 'resolved':
        return TicketStatus.resolved;
      case 'closed':
        return TicketStatus.closed;
      default:
        return TicketStatus.open;
    }
  }

  String get apiValue {
    switch (this) {
      case TicketStatus.open:
        return 'open';
      case TicketStatus.inProgress:
        return 'in_progress';
      case TicketStatus.waitingForCustomer:
        return 'waiting_for_customer';
      case TicketStatus.resolved:
        return 'resolved';
      case TicketStatus.closed:
        return 'closed';
    }
  }
}

enum TicketCategory {
  booking,
  payment,
  technical,
  complaint,
  suggestion,
  other;

  static TicketCategory fromString(String? value) {
    switch (value) {
      case 'booking':
        return TicketCategory.booking;
      case 'payment':
        return TicketCategory.payment;
      case 'technical':
        return TicketCategory.technical;
      case 'complaint':
        return TicketCategory.complaint;
      case 'suggestion':
        return TicketCategory.suggestion;
      default:
        return TicketCategory.other;
    }
  }

  String get apiValue {
    switch (this) {
      case TicketCategory.booking:
        return 'booking';
      case TicketCategory.payment:
        return 'payment';
      case TicketCategory.technical:
        return 'technical';
      case TicketCategory.complaint:
        return 'complaint';
      case TicketCategory.suggestion:
        return 'suggestion';
      case TicketCategory.other:
        return 'other';
    }
  }
}

enum TicketPriority {
  low,
  medium,
  high,
  urgent;

  static TicketPriority fromString(String? value) {
    switch (value) {
      case 'low':
        return TicketPriority.low;
      case 'high':
        return TicketPriority.high;
      case 'urgent':
        return TicketPriority.urgent;
      default:
        return TicketPriority.medium;
    }
  }

  String get apiValue {
    switch (this) {
      case TicketPriority.low:
        return 'low';
      case TicketPriority.medium:
        return 'medium';
      case TicketPriority.high:
        return 'high';
      case TicketPriority.urgent:
        return 'urgent';
    }
  }
}

class SupportMessageModel {
  const SupportMessageModel({
    required this.id,
    required this.senderId,
    required this.senderType,
    required this.message,
    required this.timestamp,
    this.attachments = const [],
  });

  final String id;
  final String senderId;
  final String senderType; // 'user' | 'staff'
  final String message;
  final DateTime timestamp;
  final List<String> attachments;

  bool get isFromStaff => senderType == 'staff';
  bool get isFromUser => senderType == 'user';

  factory SupportMessageModel.fromJson(Map<String, dynamic> json) {
    final timestampRaw = json['timestamp'] ?? json['createdAt'];
    return SupportMessageModel(
      id: (json['id'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderType: (json['senderType'] ?? 'staff').toString(),
      message: (json['message'] ?? '').toString(),
      timestamp: timestampRaw is String
          ? DateTime.tryParse(timestampRaw)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      attachments: (json['attachments'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

class SupportTicketModel {
  const SupportTicketModel({
    required this.id,
    required this.userId,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.assignedTo,
    this.messages = const [],
    this.lastMessageAt,
    this.resolvedAt,
    this.closedAt,
    this.rating,
    this.feedback,
  });

  final String id;
  final String userId;
  final String subject;
  final String description;
  final TicketCategory category;
  final TicketPriority priority;
  final TicketStatus status;
  final String? assignedTo;
  final List<SupportMessageModel> messages;
  final DateTime? lastMessageAt;
  final DateTime? resolvedAt;
  final DateTime? closedAt;
  final int? rating;
  final String? feedback;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isClosed =>
      status == TicketStatus.closed || status == TicketStatus.resolved;

  factory SupportTicketModel.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v is String && v.isNotEmpty) {
        return DateTime.tryParse(v)?.toLocal();
      }
      return null;
    }

    return SupportTicketModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: TicketCategory.fromString(json['category']?.toString()),
      priority: TicketPriority.fromString(json['priority']?.toString()),
      status: TicketStatus.fromString(json['status']?.toString()),
      assignedTo: json['assignedTo']?.toString(),
      messages: (json['messages'] as List?)
              ?.map((e) =>
                  SupportMessageModel.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      lastMessageAt: parse(json['lastMessageAt']),
      resolvedAt: parse(json['resolvedAt']),
      closedAt: parse(json['closedAt']),
      rating: json['rating'] is int ? json['rating'] as int : null,
      feedback: json['feedback']?.toString(),
      createdAt: parse(json['createdAt']) ?? DateTime.now(),
      updatedAt: parse(json['updatedAt']) ?? DateTime.now(),
    );
  }

  SupportTicketModel copyWith({
    TicketStatus? status,
    List<SupportMessageModel>? messages,
    DateTime? lastMessageAt,
  }) {
    return SupportTicketModel(
      id: id,
      userId: userId,
      subject: subject,
      description: description,
      category: category,
      priority: priority,
      status: status ?? this.status,
      assignedTo: assignedTo,
      messages: messages ?? this.messages,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      resolvedAt: resolvedAt,
      closedAt: closedAt,
      rating: rating,
      feedback: feedback,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
