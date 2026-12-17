import 'package:equatable/equatable.dart';

class SubscriptionPurchaseEntity extends Equatable {
  final String id;
  final String userId;
  final String branchId;
  final String subscriptionPlanId;
  final Map<String, dynamic> planSnapshot;
  final double? totalHours;
  final double? remainingHours;
  final double? dailyHoursLimit;
  final DateTime startedAt;

  /// Null for a grant that never expires (how the API stores admin grants).
  final DateTime? endsAt;
  final String status;
  final String paymentStatus;
  final String? qrData;
  final String? holderName;
  final String? holderImageUrl;

  const SubscriptionPurchaseEntity({
    required this.id,
    required this.userId,
    required this.branchId,
    required this.subscriptionPlanId,
    required this.planSnapshot,
    this.totalHours,
    this.remainingHours,
    this.dailyHoursLimit,
    required this.startedAt,
    required this.endsAt,
    required this.status,
    required this.paymentStatus,
    this.qrData,
    this.holderName,
    this.holderImageUrl,
  });

  bool get isExpired => endsAt != null && !endsAt!.isAfter(DateTime.now());

  /// Paid and waiting behind the holder's active one; has no dates until it starts.
  bool get isScheduled => status.toLowerCase() == 'scheduled';

  /// Whole days left, counting a partial last day; null when it never expires.
  int? get daysLeft {
    final end = endsAt;
    if (end == null) return null;
    final left = end.difference(DateTime.now());
    return left.isNegative
        ? 0
        : (left.inMinutes / Duration.minutesPerDay).ceil();
  }

  String get planTitle =>
      (planSnapshot['title'] ?? planSnapshot['planTitle'] ?? '').toString();

  String? get planImageUrl => planSnapshot['imageUrl']?.toString();

  @override
  List<Object?> get props => [id, status, paymentStatus];
}
