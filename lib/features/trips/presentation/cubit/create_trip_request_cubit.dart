import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/create_trip_request_input.dart';
import '../../domain/entities/trip_addon_entity.dart';
import '../../domain/usecases/create_trip_request_usecase.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/create_payment_intent_usecase.dart';
import 'create_trip_request_state.dart';

class CreateTripRequestCubit extends Cubit<CreateTripRequestState> {
  CreateTripRequestCubit({
    required this.createTripRequestUseCase,
  }) : _selectedDate = DateTime.now().add(const Duration(days: 1)),
       super(CreateTripRequestState.initial());

  final CreateTripRequestUseCase createTripRequestUseCase;

  String? selectedBranchId;
  String schoolName = '';
  DateTime _selectedDate;
  String? preferredTime;
  int? durationHours = 2;
  String? specialRequirements;
  String? paymentMethod;
  /// `full` or `deposit` — required by API.
  String paymentOption = 'full';
  String? couponCode;
  final List<TripAddOnEntity> _addOns = [];

  int minimumStudentsForCreate = 35;
  int studentsCount = 35;

  /// Headcount from which the hall is private; 0 when the server has no rule.
  int exclusiveStudents = 0;
  bool sharedHallAccepted = false;

  bool get needsSharedHallConsent => studentsCount < exclusiveStudents;
  double ticketPricePerStudent = 45;
  double depositPercent = 20;

  DateTime get preferredDate => _selectedDate;
  List<TripAddOnEntity> get addOns => List.unmodifiable(_addOns);

  bool get isValidBasicInfo =>
      selectedBranchId != null &&
      selectedBranchId!.isNotEmpty &&
      schoolName.isNotEmpty &&
      preferredTime != null &&
      preferredTime!.isNotEmpty &&
      minimumStudentsForCreate > 0 &&
      studentsCount >= minimumStudentsForCreate &&
      (!needsSharedHallConsent || sharedHallAccepted);

  void updateSelectedBranchId(String? value) {
    selectedBranchId = value;
  }

  void updateSchoolName(String value) {
    schoolName = value;
  }

  void updateStudentsCount(int value) {
    studentsCount = value;
  }

  void updatePreferredDate(DateTime value) {
    _selectedDate = value;
  }

  void updatePreferredTime(String? value) {
    preferredTime = value;
  }

  void updateDurationHours(int? value) {
    durationHours = value;
  }

  void updateSpecialRequirements(String? value) {
    specialRequirements = value;
  }

  void updatePaymentMethod(String? value) {
    paymentMethod = value;
  }

  void updatePaymentOption(String value) {
    paymentOption = value == 'deposit' ? 'deposit' : 'full';
  }

  void applyTripConfig(Map<String, dynamic> cfg) {
    final m = cfg['minimumStudents'];
    if (m is int) {
      minimumStudentsForCreate = m;
    } else if (m is num) {
      minimumStudentsForCreate = m.toInt();
    }
    final exclusive = cfg['exclusiveStudents'];
    exclusiveStudents = exclusive is num ? exclusive.toInt() : 0;
    if (studentsCount < minimumStudentsForCreate) {
      studentsCount = minimumStudentsForCreate;
    }

    final dynamic ticketPriceRaw =
        cfg['pricePerStudent'] ?? cfg['ticketPrice'] ?? cfg['studentTicketPrice'];
    if (ticketPriceRaw is num) {
      ticketPricePerStudent = ticketPriceRaw.toDouble();
    } else if (ticketPriceRaw is String) {
      ticketPricePerStudent =
          double.tryParse(ticketPriceRaw) ?? ticketPricePerStudent;
    }

    final dynamic depositRaw =
        cfg['depositPercent'] ?? cfg['depositPercentage'] ?? cfg['downPaymentPercent'];
    if (depositRaw is num) {
      depositPercent = depositRaw.toDouble();
    } else if (depositRaw is String) {
      depositPercent = double.tryParse(depositRaw) ?? depositPercent;
    }
  }

  void addAddon(TripAddOnEntity addon) {
    _addOns.removeWhere((a) => a.id == addon.id);
    _addOns.add(addon);
  }

  void removeAddon(String addonId) {
    _addOns.removeWhere((addon) => addon.id == addonId);
  }

  Future<void> submit() async {
    if (!isValidBasicInfo) {
      emit(
        state.copyWith(
          errorMessage:
              'trip_err_incomplete_form'.tr(),
        ),
      );
      return;
    }

    emit(state.copyWith(isSubmitting: true, errorMessage: null));

    try {
      final input = CreateTripRequestInput(
        branchId: selectedBranchId,
        schoolName: schoolName,
        studentsCount: studentsCount,
        preferredDate: _selectedDate,
        preferredTime: preferredTime,
        durationHours: durationHours,
        specialRequirements: specialRequirements,
        addOns: _addOns,
        paymentMethod: paymentMethod,
        paymentOption: paymentOption,
        couponCode: couponCode,
      );

      final requestId = await createTripRequestUseCase(input);

      emit(state.copyWith(isSubmitting: false, requestId: requestId));
    } catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.toString()));
    }
  }

  Future<void> initiatePayFirstRequest() async {
    if (!isValidBasicInfo) {
      emit(
        state.copyWith(
          errorMessage:
              'trip_err_incomplete_form'.tr(),
        ),
      );
      return;
    }

    // A fresh state, not copyWith: copyWith keeps the previous attempt's
    // paymentId/method, and the wizard reopened that payment page at once.
    emit(
      CreateTripRequestState(isSubmitting: true, requestId: state.requestId),
    );

    try {
      payments_di.initPayments();
      final createIntent = payments_di.sl<CreatePaymentIntentUseCase>();

      final d = _selectedDate;
      final dateStr =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

      final tripPayload = <String, dynamic>{
        'branchId': selectedBranchId,
        'schoolName': schoolName,
        'studentsCount': studentsCount,
        'preferredDate': dateStr,
        'preferredTime': preferredTime,
        'durationHours': durationHours,
        'specialRequirements': specialRequirements,
        'paymentOption': paymentOption,
        if (needsSharedHallConsent) 'sharedHallAccepted': sharedHallAccepted,
        if (couponCode != null && couponCode!.trim().isNotEmpty)
          'couponCode': couponCode!.trim(),
        'addOns':
            _addOns
                .map(
                  (a) => {
                    'id': a.id,
                    'name': a.name,
                    'price': a.price,
                    'quantity': a.quantity,
                  },
                )
                .toList(),
      };

      final intent = await createIntent(
        tripRequestPayload: tripPayload,
        method: paymentMethod ?? 'credit_card',
      );

      emit(
        state.copyWith(
          isSubmitting: false,
          paymentId: intent.paymentId,
          paymentAmount: intent.amount ?? 0.0,
          paymentMethod: paymentMethod ?? 'credit_card',
          tripPayload: tripPayload,
        ),
      );
    } catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.toString()));
    }
  }
}
