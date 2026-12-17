import 'package:equatable/equatable.dart';

class CreateTripRequestState extends Equatable {
  final bool isSubmitting;
  final String? requestId;
  final String? errorMessage;

  // Pay-first fields
  final String? paymentId;
  final double? paymentAmount;
  final String? paymentMethod;
  final Map<String, dynamic>? tripPayload;

  const CreateTripRequestState({
    required this.isSubmitting,
    this.requestId,
    this.errorMessage,
    this.paymentId,
    this.paymentAmount,
    this.paymentMethod,
    this.tripPayload,
  });

  factory CreateTripRequestState.initial() {
    return const CreateTripRequestState(
      isSubmitting: false,
      requestId: null,
      errorMessage: null,
    );
  }

  CreateTripRequestState copyWith({
    bool? isSubmitting,
    String? requestId,
    String? errorMessage,
    String? paymentId,
    double? paymentAmount,
    String? paymentMethod,
    Map<String, dynamic>? tripPayload,
  }) {
    return CreateTripRequestState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      requestId: requestId ?? this.requestId,
      errorMessage: errorMessage,
      paymentId: paymentId ?? this.paymentId,
      paymentAmount: paymentAmount ?? this.paymentAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      tripPayload: tripPayload ?? this.tripPayload,
    );
  }

  @override
  List<Object?> get props => [
    isSubmitting,
    requestId,
    errorMessage,
    paymentId,
    paymentAmount,
    paymentMethod,
    tripPayload,
  ];
}

