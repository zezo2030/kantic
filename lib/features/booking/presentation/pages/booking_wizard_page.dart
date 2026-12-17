// Booking Wizard Page - Multi-step booking flow
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/addon_scope_filter.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../cubit/booking_cubit.dart';
import '../cubit/booking_state.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../../core/routes/app_route_generator.dart';
import '../widgets/date_time_selector.dart';
import '../widgets/booking_summary_card.dart';
import '../widgets/coupon_input.dart';
import '../widgets/special_requests_input.dart';
import '../widgets/contact_phone_input.dart';
import '../widgets/price_breakdown_card.dart';
import '../widgets/slot_selector.dart';
import '../../domain/entities/addon_entity.dart';
import '../../domain/entities/quote_entity.dart';
import '../../domain/entities/time_slot_entity.dart';
import 'booking_details_page.dart';
import '../../di/booking_injection.dart' as booking_di;

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class BookingWizardPage extends StatefulWidget {
  final String branchId;
  final String branchName;

  const BookingWizardPage({
    super.key,
    required this.branchId,
    required this.branchName,
  });

  @override
  State<BookingWizardPage> createState() => _BookingWizardPageState();
}

class _BookingWizardPageState extends State<BookingWizardPage> {
  // Current step (0-3)
  int _currentStep = 0;
  final int _totalSteps = 4;

  // Step 1: Date, Time, Slot
  DateTime? selectedDate;
  TimeSlotEntity? selectedSlot;
  int durationHours = 2;
  int slotMinutes = 60;
  List<TimeSlotEntity> availableSlots = [];
  bool isLoadingSlots = false;
  String? slotsError;
  int? maxDurationForSlot;

  // Step 2: Add-ons
  List<String> selectedAddOnIds = [];
  List<Map<String, dynamic>> selectedAddOns = [];
  List<AddOnEntity> availableAddOns = [];

  // Step 3: Persons
  int personsCount = 10;
  String? contactPhone;

  // Step 4: Review & Confirm
  String? couponCode;
  String? specialRequests;
  QuoteEntity? currentQuote;
  bool isLoadingQuote = false;

  // BookingCubit instance
  late BookingCubit _bookingCubit;

  @override
  void initState() {
    super.initState();
    _bookingCubit = booking_di.sl<BookingCubit>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Check if user is guest
      final authState = context.read<AuthCubit>().state;
      if (authState is Guest) {
        // Redirect to login
        Navigator.of(context).pop();
        Navigator.pushNamed(context, AppRoutes.login);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('login_required'.tr()),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      _loadAddOns();
    });
  }

  @override
  void dispose() {
    _bookingCubit.close();
    super.dispose();
  }

  Future<void> _loadAddOns() async {
    try {
      final response = await DioClient.instance.get(
        '${ApiConstants.baseUrl}/content/branches/${widget.branchId}/addons',
      );
      final data = response.data;
      if (data is List) {
        final scopedAddOns = filterAddOnsForScope(
          data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
          AddOnScope.hallBooking,
        );
        setState(() {
          availableAddOns = scopedAddOns
              .map(
                (e) => AddOnEntity(
                  id: e['id']?.toString() ?? '',
                  name: e['name']?.toString() ?? '',
                  price: (e['price'] as num?)?.toDouble() ?? 0.0,
                  quantity: (e['defaultQuantity'] as int?) ?? 1,
                ),
              )
              .where((addOn) => addOn.id.isNotEmpty)
              .toList();
        });
      }
    } catch (_) {
      // Fallback to mock data if API fails
      setState(() {
        availableAddOns = [
          const AddOnEntity(
            id: '11111111-1111-1111-1111-111111111111',
            name: 'Decoration Package',
            price: 150.0,
            quantity: 1,
          ),
          const AddOnEntity(
            id: '22222222-2222-2222-2222-222222222222',
            name: 'Sound System',
            price: 100.0,
            quantity: 1,
          ),
          const AddOnEntity(
            id: '33333333-3333-3333-3333-333333333333',
            name: 'Lighting Package',
            price: 80.0,
            quantity: 1,
          ),
        ];
      });
    }
  }

  void _fetchSlotsForDate() {
    final date = selectedDate;
    if (date == null) {
      setState(() {
        availableSlots = [];
        slotsError = null;
        selectedSlot = null;
      });
      return;
    }

    final normalizedDate = DateTime(date.year, date.month, date.day);
    _bookingCubit.fetchBranchSlots(
      branchId: widget.branchId,
      date: normalizedDate,
      durationHours: durationHours,
      persons: personsCount,
    );
  }

  void _onSlotSelected(TimeSlotEntity slot) {
    setState(() {
      selectedSlot = slot;
      selectedDate = DateTime(
        slot.start.year,
        slot.start.month,
        slot.start.day,
      );

      // Calculate max duration from consecutive slots
      var maxHours = (slot.consecutiveSlots * slotMinutes) ~/ 60;
      if (maxHours == 0 && slot.consecutiveSlots > 0) {
        maxHours = 1;
      }
      maxDurationForSlot = maxHours > 0 ? maxHours : null;

      // Adjust duration if it exceeds max
      if (maxDurationForSlot != null && durationHours > maxDurationForSlot!) {
        durationHours = maxDurationForSlot!;
      }
    });
    _requestQuote();
  }

  void _requestQuote() async {
    if (selectedSlot == null) return;

    // #region agent log
    final clientNow = DateTime.now();
    final clientNowUtc = clientNow.toUtc();
    final clientNowIso = clientNow.toIso8601String();
    final clientNowUtcIso = clientNowUtc.toIso8601String();
    // #endregion

    // نضيف هامش زمني صغير (دقيقة واحدة) لتجنب مشاكل التوقيت
    final now = DateTime.now().add(const Duration(minutes: 1));
    final start = selectedSlot!.start;

    // #region agent log
    final startUtc = start.toUtc();
    final startIso = start.toIso8601String();
    final startUtcIso = startUtc.toIso8601String();
    final isBeforeCheck = start.isBefore(now);
    final isAtSameMomentCheck = start.isAtSameMomentAs(now);
    final timeDiffMs = start.difference(now).inMilliseconds;
    // #endregion

    if (start.isBefore(now) || start.isAtSameMomentAs(now)) {
      // #region agent log
      final logData = {
        'sessionId': 'debug-session',
        'runId': 'run1',
        'hypothesisId': 'A',
        'location': 'booking_wizard_page.dart:199',
        'message': 'Client validation failed - slot in past',
        'data': {
          'clientNow': clientNowIso,
          'clientNowUtc': clientNowUtcIso,
          'slotStart': startIso,
          'slotStartUtc': startUtcIso,
          'nowWithBuffer': now.toIso8601String(),
          'isBefore': isBeforeCheck,
          'isAtSameMoment': isAtSameMomentCheck,
          'timeDiffMs': timeDiffMs,
        },
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      try {
        final file = await File(
          r'c:\Users\HP\Desktop\loop\.cursor\debug.log',
        ).open(mode: FileMode.append);
        await file.writeString('${jsonEncode(logData)}\n');
        await file.close();
      } catch (e) {}
      // #endregion
      setState(() => isLoadingQuote = false);
      return;
    }

    // #region agent log
    final logData2 = {
      'sessionId': 'debug-session',
      'runId': 'run1',
      'hypothesisId': 'B',
      'location': 'booking_wizard_page.dart:206',
      'message': 'Client validation passed - sending quote request',
      'data': {
        'clientNow': clientNowIso,
        'clientNowUtc': clientNowUtcIso,
        'slotStart': startIso,
        'slotStartUtc': startUtcIso,
        'nowWithBuffer': now.toIso8601String(),
        'timeDiffMs': timeDiffMs,
        'timezoneOffset': start.timeZoneOffset.inHours,
        'isUtc': start.isUtc,
      },
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
    try {
      final file2 = await File(
        r'c:\Users\HP\Desktop\loop\.cursor\debug.log',
      ).open(mode: FileMode.append);
      await file2.writeString('${jsonEncode(logData2)}\n');
      await file2.close();
    } catch (e) {}
    // #endregion

    setState(() => isLoadingQuote = true);

    _bookingCubit.getQuote(
      branchId: widget.branchId,
      startTime: start,
      durationHours: durationHours,
      persons: personsCount,
      addOns: selectedAddOns,
      couponCode: couponCode,
    );
  }

  bool _canProceedFromStep(int step) {
    switch (step) {
      case 0: // Date & Time
        return selectedDate != null && selectedSlot != null;
      case 1: // Add-ons (optional, always can proceed)
        return true;
      case 2: // Persons
        return personsCount >= 1;
      case 3: // Review (always can proceed if reached)
        return true;
      default:
        return false;
    }
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1 && _canProceedFromStep(_currentStep)) {
      setState(() => _currentStep++);

      // Request quote when moving to review step
      if (_currentStep == 3) {
        _requestQuote();
      }
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  void _confirmBooking() {
    if (selectedSlot == null) return;

    // تحقق نهائي قبل الإرسال
    // نضيف هامش زمني صغير (دقيقة واحدة) لتجنب مشاكل التوقيت
    final now = DateTime.now().add(const Duration(minutes: 1));
    final start = selectedSlot!.start;
    if (start.isBefore(now) || start.isAtSameMomentAs(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('cannot_book_past_time'.tr()),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    _bookingCubit.createBooking(
      branchId: widget.branchId,
      startTime: start,
      durationHours: durationHours,
      persons: personsCount,
      couponCode: couponCode,
      addOns: selectedAddOns,
      specialRequests: specialRequests,
      contactPhone: contactPhone,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bookingCubit,
      child: BlocConsumer<BookingCubit, BookingState>(
        listener: (context, state) {
          if (state is BookingSuccessWithData) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('booking_success'.tr()),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => BookingDetailsPage(
                  booking: state.booking,
                  quote: state.quote,
                ),
              ),
            );
          } else if (state is BookingError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state is QuoteLoaded) {
            setState(() {
              currentQuote = state.quote;
              isLoadingQuote = false;
            });
          } else if (state is QuoteError) {
            setState(() => isLoadingQuote = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state is SlotsLoading) {
            setState(() {
              isLoadingSlots = true;
              slotsError = null;
            });
          } else if (state is SlotsLoaded) {
            setState(() {
              isLoadingSlots = false;
              slotsError = null;
              slotMinutes = state.branchSlots.slotMinutes;
              availableSlots = state.branchSlots.slots;
            });

            // Auto-select first available slot if none selected
            if (selectedSlot == null && availableSlots.isNotEmpty) {
              TimeSlotEntity? firstAvailable;
              for (final slot in availableSlots) {
                if (slot.available) {
                  firstAvailable = slot;
                  break;
                }
              }
              firstAvailable ??= availableSlots.first;
              _onSlotSelected(firstAvailable);
            }
          } else if (state is SlotsError) {
            setState(() {
              isLoadingSlots = false;
              slotsError = state.message;
              availableSlots = [];
            });
          }
        },
        builder: (context, state) {
          final isBooking = state is BookingLoading;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: _cream,
              body: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    const _TopBar(),
                    _buildProgressIndicator(),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0, 0.04),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: KeyedSubtree(
                            key: ValueKey(_currentStep),
                            child: _buildStepContent(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: _buildBottomBar(isBooking),
            ),
          );
        },
      ),
    );
  }

  /// Four emoji stops joined by a line that fills as the guide moves on.
  Widget _buildProgressIndicator() {
    const icons = ['📅', '✨', '👥', '✅'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Row(
        children: [
          for (var i = 0; i < _totalSteps; i++) ...[
            if (i > 0)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    gradient: i <= _currentStep
                        ? const LinearGradient(colors: _ember)
                        : null,
                    color: i <= _currentStep ? null : _peach,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            _StepDot(
              emoji: icons[i],
              active: i == _currentStep,
              done: i < _currentStep,
              label: _getStepTitle(i),
            ),
          ],
        ],
      ),
    );
  }

  String _getStepTitle(int step) {
    switch (step) {
      case 0:
        return 'booking_step_date_time'.tr();
      case 1:
        return 'booking_step_addons'.tr();
      case 2:
        return 'booking_step_persons'.tr();
      case 3:
        return 'booking_step_review'.tr();
      default:
        return '';
    }
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1DateTimeSlot();
      case 1:
        return _buildStep2AddOns();
      case 2:
        return _buildStep3Persons();
      case 3:
        return _buildStep4Review();
      default:
        return const SizedBox.shrink();
    }
  }

  /// The guide's question for the current step.
  Widget _guide(String question, {String? hint}) {
    return _GuideBubble(
      step: _currentStep,
      total: _totalSteps,
      stepTitle: _getStepTitle(_currentStep),
      question: question,
      hint: hint,
    );
  }

  Widget _buildStep1DateTimeSlot() {
    final maxHours = maxDurationForSlot ?? 12;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _guide(
          'booking_guide_q_date'.tr(args: [widget.branchName]),
          hint: 'booking_subtitle'.tr(),
        ),
        const SizedBox(height: 16),

        // Date Selector
        DateTimeSelector(
          selectedDate: selectedDate,
          selectedTime: null,
          onDateChanged: (date) {
            setState(() {
              selectedDate = date;
              selectedSlot = null;
            });
            _fetchSlotsForDate();
          },
          onTimeChanged: null,
          showTimeSelector: false,
        ),
        const SizedBox(height: 14),

        // Slot Selector
        SlotSelector(
          slots: availableSlots,
          selectedSlot: selectedSlot,
          slotMinutes: slotMinutes,
          selectedDurationHours: durationHours,
          isLoading: isLoadingSlots,
          errorMessage: slotsError,
          onSlotSelected: _onSlotSelected,
        ),

        // Duration as big hour chips, once a slot is picked.
        if (selectedSlot != null) ...[
          const SizedBox(height: 20),
          _MiniBubble(text: 'booking_guide_q_duration'.tr(), emoji: '⏱️'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var h = 1; h <= maxHours; h++)
                _ChoiceChip(
                  big: '$h',
                  small: 'hours'.tr(),
                  selected: durationHours == h,
                  onTap: () {
                    setState(() => durationHours = h);
                    _requestQuote();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          _Caption(
            maxDurationForSlot != null
                ? '${'max'.tr()}: $maxDurationForSlot ${'hours'.tr()}'
                : 'duration_note'.tr(),
          ),
        ],
      ],
    );
  }

  void _toggleAddOn(AddOnEntity addOn) {
    final addOnIds = List<String>.of(selectedAddOnIds);
    addOnIds.contains(addOn.id)
        ? addOnIds.remove(addOn.id)
        : addOnIds.add(addOn.id);
    setState(() {
      selectedAddOnIds = addOnIds;
      selectedAddOns = availableAddOns
          .where((addOn) => addOnIds.contains(addOn.id))
          .map((addOn) => {'id': addOn.id, 'quantity': 1})
          .toList();
    });
    _requestQuote();
  }

  Widget _buildStep2AddOns() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _guide('booking_guide_q_addons'.tr(), hint: 'select_addons'.tr()),
        const SizedBox(height: 16),
        if (availableAddOns.isEmpty)
          const _EmptyAddOns()
        else
          LayoutBuilder(
            builder: (context, c) {
              final w = (c.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < availableAddOns.length; i++)
                    SizedBox(
                          width: w,
                          child: _AddOnChip(
                            addOn: availableAddOns[i],
                            emoji: _addOnEmojis[i % _addOnEmojis.length],
                            selected: selectedAddOnIds.contains(
                              availableAddOns[i].id,
                            ),
                            onTap: () => _toggleAddOn(availableAddOns[i]),
                          ),
                        )
                        .animate()
                        .fadeIn(delay: (60 * i).ms, duration: 250.ms)
                        .scale(
                          begin: const Offset(0.9, 0.9),
                          end: const Offset(1, 1),
                          delay: (60 * i).ms,
                          curve: Curves.easeOutBack,
                        ),
                ],
              );
            },
          ),
      ],
    );
  }

  static const _addOnEmojis = ['🎈', '🎵', '💡', '🎂', '🎉', '📸', '🍿'];
  static const _personPresets = [10, 20, 30, 50, 100];

  void _setPersons(int persons) {
    HapticFeedback.selectionClick();
    setState(() => personsCount = persons);
    _requestQuote();
  }

  Widget _buildStep3Persons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _guide('booking_guide_q_persons'.tr(), hint: 'min_persons'.tr()),
        const SizedBox(height: 16),

        // Big counter with round - / + buttons (1..200).
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _RoundStep(
                    icon: Icons.remove_rounded,
                    onTap: personsCount > 1
                        ? () => _setPersons(personsCount - 1)
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Text(
                            '$personsCount',
                            key: ValueKey(personsCount),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 52,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                              height: 1.1,
                            ),
                          ),
                        ),
                        Text(
                          '👥 ${'persons'.tr()}',
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _brown,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _RoundStep(
                    icon: Icons.add_rounded,
                    onTap: personsCount < 200
                        ? () => _setPersons(personsCount + 1)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _personPresets)
                    _ChoiceChip(
                      big: '$p',
                      small: null,
                      compact: true,
                      selected: personsCount == p,
                      onTap: () => _setPersons(p),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        ContactPhoneInput(
          onPhoneChanged: (phone) {
            setState(() => contactPhone = phone);
          },
        ),
      ],
    );
  }

  Widget _buildStep4Review() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _guide('booking_guide_q_review'.tr(), hint: 'review_booking'.tr()),
        const SizedBox(height: 16),

        // Booking Summary
        BookingSummaryCard(
          hallName: widget.branchName,
          selectedDate: selectedDate,
          selectedTime: selectedSlot != null
              ? TimeOfDay(
                  hour: selectedSlot!.start.hour,
                  minute: selectedSlot!.start.minute,
                )
              : null,
          durationHours: durationHours,
          personsCount: personsCount,
          quote: currentQuote,
          couponCode: couponCode,
          selectedAddOns: selectedAddOns,
          specialRequests: specialRequests,
          contactPhone: contactPhone,
        ),
        const SizedBox(height: 14),

        // Price Breakdown
        PriceBreakdownCard(
          quote: currentQuote,
          isLoading: isLoadingQuote,
          durationHours: durationHours,
        ),
        const SizedBox(height: 14),

        // Coupon Input
        CouponInputWidget(
          onCouponChanged: (coupon) {
            setState(() => couponCode = coupon);
            _requestQuote();
          },
          isLoading: isLoadingQuote,
        ),
        const SizedBox(height: 14),

        // Special Requests
        SpecialRequestsInput(
          onRequestsChanged: (requests) {
            setState(() => specialRequests = requests);
          },
        ),
      ],
    );
  }

  Widget _buildBottomBar(bool isBooking) {
    final canProceed = _canProceedFromStep(_currentStep);
    final isLastStep = _currentStep == _totalSteps - 1;
    final enabled = canProceed && !isBooking;

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: const Border(top: BorderSide(color: _peach, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.1),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Row(
        children: [
          // Back button
          if (_currentStep > 0) ...[
            GestureDetector(
              onTap: isBooking ? null : _previousStep,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: _cream,
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(color: _peach, width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.arrow_back_rounded,
                      size: 18,
                      color: _brown,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'previous'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _brown,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],

          // Next/Confirm button
          Expanded(
            child: GestureDetector(
              onTap: enabled
                  ? () {
                      HapticFeedback.lightImpact();
                      isLastStep ? _confirmBooking() : _nextStep();
                    }
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 54,
                decoration: BoxDecoration(
                  gradient: enabled
                      ? const LinearGradient(colors: _ember)
                      : null,
                  color: enabled ? null : _peach,
                  borderRadius: BorderRadius.circular(27),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: _ember.last.withValues(alpha: 0.3),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: isBooking
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isLastStep
                                ? 'confirm_booking'.tr()
                                : 'continue_step'.tr(),
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: enabled ? Colors.white : _brown,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isLastStep ? '🎉' : '👉',
                            style: const TextStyle(fontSize: 17),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _ink,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'booking_wizard_title'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.emoji,
    required this.active,
    required this.done,
    required this.label,
  });

  final String emoji;
  final bool active;
  final bool done;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        width: active ? 46 : 36,
        height: active ? 46 : 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: active || done
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _ember,
                )
              : null,
          color: active || done ? null : Colors.white,
          border: Border.all(
            color: active ? Colors.white : _peach,
            width: active ? 3 : 1.5,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: done
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
            : Text(emoji, style: TextStyle(fontSize: active ? 20 : 15)),
      ),
    );
  }
}

/// The friendly guide: a bouncing mascot with a speech bubble that asks
/// this step's question.
class _GuideBubble extends StatelessWidget {
  const _GuideBubble({
    required this.step,
    required this.total,
    required this.stepTitle,
    required this.question,
    this.hint,
  });

  final int step;
  final int total;
  final String stepTitle;
  final String question;
  final String? hint;

  static const _faces = ['🦊', '🦊', '🦊', '🥳'];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _sun,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: _sun.withValues(alpha: 0.5),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                _faces[step.clamp(0, _faces.length - 1)],
                style: const TextStyle(fontSize: 28),
              ),
            )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: 0, end: -5, duration: 700.ms, curve: Curves.easeOut),
        const SizedBox(width: 6),
        Expanded(
          child:
              Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Bubble tail pointing at the mascot.
                      PositionedDirectional(
                        start: -7,
                        bottom: 14,
                        child: Transform.rotate(
                          angle: 0.785,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: _peach, width: 1.5),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: const BorderRadiusDirectional.only(
                            topStart: Radius.circular(22),
                            topEnd: Radius.circular(22),
                            bottomEnd: Radius.circular(22),
                            bottomStart: Radius.circular(6),
                          ),
                          border: Border.all(color: _peach, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: _brown.withValues(alpha: 0.08),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${'booking_guide_step'.tr(args: ['${step + 1}', '$total'])} · $stepTitle',
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _ember.last,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              question,
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                                height: 1.4,
                              ),
                            ),
                            if (hint != null && hint!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                hint!,
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _brown,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  )
                  .animate()
                  .fadeIn(duration: 300.ms)
                  .scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1, 1),
                    alignment: AlignmentDirectional.bottomStart.resolve(
                      Directionality.of(context),
                    ),
                    curve: Curves.easeOutBack,
                    duration: 380.ms,
                  ),
        ),
      ],
    );
  }
}

/// A smaller follow-up question from the guide inside the same step.
class _MiniBubble extends StatelessWidget {
  const _MiniBubble({required this.text, required this.emoji});

  final String text;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: _sun.withValues(alpha: 0.3),
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(18),
            topEnd: Radius.circular(18),
            bottomEnd: Radius.circular(18),
            bottomStart: Radius.circular(4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 250.ms).slideX(begin: -0.05);
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'MontserratArabic',
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: _brown,
      ),
    );
  }
}

/// A big rounded answer chip: a large number with an optional small unit.
class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.big,
    required this.small,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String big;
  final String? small;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedScale(
        scale: selected ? 1.06 : 1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: compact ? 56 : 66,
          height: compact ? 44 : 66,
          decoration: BoxDecoration(
            gradient: selected ? const LinearGradient(colors: _ember) : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(compact ? 16 : 22),
            border: Border.all(
              color: selected ? Colors.white : _peach,
              width: selected ? 2.5 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? _ember.last.withValues(alpha: 0.28)
                    : _brown.withValues(alpha: 0.06),
                blurRadius: selected ? 12 : 6,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                big,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: compact ? 16 : 22,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : _ink,
                  height: 1.1,
                ),
              ),
              if (small != null)
                Text(
                  small!,
                  style: TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? Colors.white.withValues(alpha: 0.9)
                        : _brown,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundStep extends StatelessWidget {
  const _RoundStep({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: on ? const LinearGradient(colors: _ember) : null,
          color: on ? null : _peach,
          boxShadow: on
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Icon(icon, color: on ? Colors.white : _brown, size: 26),
      ),
    );
  }
}

/// One add-on as a big toggle card: emoji, name, price, and a tick badge.
class _AddOnChip extends StatelessWidget {
  const _AddOnChip({
    required this.addOn,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final AddOnEntity addOn;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final price = addOn.price % 1 == 0
        ? addOn.price.toStringAsFixed(0)
        : addOn.price.toStringAsFixed(2);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: selected ? _sun.withValues(alpha: 0.25) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? _ember.first : _peach,
            width: selected ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 30)),
                const Spacer(),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: selected
                        ? const LinearGradient(colors: _ember)
                        : null,
                    color: selected ? null : _cream,
                    border: Border.all(
                      color: selected ? Colors.white : _peach,
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              addOn.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: _ink,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '+$price ${'currency'.tr()}',
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: _ember.last,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAddOns extends StatelessWidget {
  const _EmptyAddOns();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        children: [
          const Text('🎈', style: TextStyle(fontSize: 48))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 1300.ms),
          const SizedBox(height: 10),
          Text(
            'no_addons_available'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}
