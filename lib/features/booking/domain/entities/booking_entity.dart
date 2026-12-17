// Booking Entity - Domain Layer
import 'package:equatable/equatable.dart';

class BookingTicketRef extends Equatable {
  final String id;
  final String status;
  final Map<String, dynamic>? metadata;

  /// بداية/نهاية صلاحية التذكرة كما يرسلها الباك اند.
  /// تكون `null` للتذاكر المجانية المفتوحة (بلا تاريخ محدد) التي تُفعّل
  /// عند أول مسح، فلا نعرض لها نطاق تواريخ مضلِّل.
  final DateTime? validFrom;
  final DateTime? validUntil;

  const BookingTicketRef({
    required this.id,
    required this.status,
    this.metadata,
    this.validFrom,
    this.validUntil,
  });

  @override
  List<Object?> get props => [id, status, metadata, validFrom, validUntil];
}

class BookingEntity extends Equatable {
  final String id;
  final String userId;
  final String branchId;
  final DateTime startTime;
  final int durationHours;
  final int persons;
  final double totalPrice;
  final String status;
  final String? couponCode;
  final double? discountAmount;
  final String? specialRequests;
  final String? contactPhone;
  final DateTime? cancelledAt;
  final String? cancellationReason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<String, dynamic>? metadata;
  final String? branchNameAr;
  final String? branchNameEn;
  final List<BookingTicketRef> ticketRefs;

  const BookingEntity({
    required this.id,
    required this.userId,
    required this.branchId,
    required this.startTime,
    required this.durationHours,
    required this.persons,
    required this.totalPrice,
    required this.status,
    this.couponCode,
    this.discountAmount,
    this.specialRequests,
    this.contactPhone,
    this.cancelledAt,
    this.cancellationReason,
    required this.createdAt,
    required this.updatedAt,
    this.metadata,
    this.branchNameAr,
    this.branchNameEn,
    this.ticketRefs = const [],
  });

  /// السعر الصافي المطلوب دفعه بعد خصم الكوبون.
  /// الباك إند يحفظ [totalPrice] بعد طرح الخصم أصلاً (quote.totalPrice)،
  /// و[discountAmount] للعرض فقط؛ طرحه مرة أخرى كان يُظهر سعراً أقل مما يُدفع.
  double get netPrice => totalPrice < 0 ? 0 : totalPrice;

  @override
  List<Object?> get props => [
        id,
        userId,
        branchId,
        startTime,
        durationHours,
        persons,
        totalPrice,
        status,
        couponCode,
        discountAmount,
        specialRequests,
        contactPhone,
        cancelledAt,
        cancellationReason,
        createdAt,
        updatedAt,
        metadata,
        branchNameAr,
        branchNameEn,
        ticketRefs,
      ];
}
