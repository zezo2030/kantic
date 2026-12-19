import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconsax/iconsax.dart';

import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';
import '../../../wallet/di/wallet_injection.dart' as wallet_di;
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../di/trips_injection.dart' as trips_di;
import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/routes/app_route_generator.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/coupon_field.dart';
import '../../../../core/widgets/reward_offer.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/addon_scope_filter.dart';
import '../../../../core/utils/event_time_slot_display.dart';

import '../../domain/repositories/trips_repository.dart';
import '../../domain/entities/trip_addon_entity.dart';
import '../cubit/create_trip_request_cubit.dart';
import '../cubit/create_trip_request_state.dart';
import '../../../../core/navigation/login_gate.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = Color(0xFFFFF6EC);
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

// Keeps Latin times like "9:30 AM" in order inside Arabic text.
final _ltrStart = String.fromCharCode(0x2066);
final _ltrEnd = String.fromCharCode(0x2069);

int _durationHoursFromTripSlotLabel(String slot) {
  try {
    final parts = slot.split('-');
    if (parts.length != 2) return 2;
    final s = parts[0].trim().split(':');
    final e = parts[1].trim().split(':');
    final sh = int.parse(s[0]);
    final sm = int.parse(s.length > 1 ? s[1] : '0');
    final eh = int.parse(e[0]);
    final em = int.parse(e.length > 1 ? e[1] : '0');
    final minutes = eh * 60 + em - (sh * 60 + sm);
    final h = (minutes / 60).ceil();
    return h.clamp(1, 24);
  } catch (_) {
    return 2;
  }
}

class TripRequestWizardPage extends StatefulWidget {
  final String? branchId;

  const TripRequestWizardPage({super.key, this.branchId});

  @override
  State<TripRequestWizardPage> createState() => _TripRequestWizardPageState();
}

class _TripRequestWizardPageState extends State<TripRequestWizardPage>
    with TickerProviderStateMixin {
  int _currentStep = 0;
  final int _totalSteps = 2;

  late final CreateTripRequestCubit _cubit;
  final _formKey = GlobalKey<FormState>();
  final _schoolNameController = TextEditingController();
  final _specialRequestController = TextEditingController();
  final _studentsCountController = TextEditingController();

  List<Map<String, dynamic>> availableBranches = [];
  bool isLoadingBranches = false;
  String? branchesError;
  bool _walletConfirmationStarted = false;
  bool _navigatedToPaymentSuccess = false;
  double _couponDiscount = 0;

  List<String> tripTimeSlots = [];
  String? selectedTripSlotLabel;
  bool tripConfigLoading = false;
  String? tripConfigError;
  Map<String, dynamic> tripConfig = {};
  final Map<String, int> tripAddonQtyById = {};

  late AnimationController _stepController;
  final _scrollController = ScrollController();

  void _scrollToTop() {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    _cubit = trips_di.sl<CreateTripRequestCubit>();
    _studentsCountController.text = _cubit.studentsCount.toString();
    _stepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _stepController.forward();
    _loadBranches();

    if (widget.branchId != null) {
      _cubit.updateSelectedBranchId(widget.branchId!);
    }
  }

  @override
  void dispose() {
    _stepController.dispose();
    _scrollController.dispose();
    _cubit.close();
    _schoolNameController.dispose();
    _specialRequestController.dispose();
    _studentsCountController.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    setState(() {
      isLoadingBranches = true;
      branchesError = null;
    });

    try {
      final response = await DioClient.instance.get(
        '${ApiConstants.baseUrl}/content/branches',
      );
      if (response.data is List) {
        setState(() {
          availableBranches = List<Map<String, dynamic>>.from(
            response.data,
          ).where((branch) => branch['hasSchoolTrips'] != false).toList();
          isLoadingBranches = false;
          final selectedId = _cubit.selectedBranchId;
          if (selectedId != null &&
              selectedId.isNotEmpty &&
              !availableBranches.any((branch) => branch['id'] == selectedId)) {
            _cubit.updateSelectedBranchId(null);
          }
        });
      } else {
        setState(() {
          branchesError = 'Failed to load branches';
          isLoadingBranches = false;
        });
      }
    } catch (e) {
      setState(() {
        branchesError = 'Failed to load branches: ${e.toString()}';
        isLoadingBranches = false;
        availableBranches = [
          {
            'id': '1',
            'name_ar': 'trip_main_branch'.tr(),
            'name_en': 'trip_main_branch_en'.tr(),
          },
          {
            'id': '2',
            'name_ar': 'trip_north_branch'.tr(),
            'name_en': 'trip_north_branch_en'.tr(),
          },
          {
            'id': '3',
            'name_ar': 'trip_south_branch'.tr(),
            'name_en': 'trip_south_branch_en'.tr(),
          },
        ];
      });
    }
  }

  Future<void> _fetchTripConfig() async {
    final branchId = _cubit.selectedBranchId;
    if (branchId == null || branchId.isEmpty) {
      setState(() {
        tripTimeSlots = [];
        tripConfigError = null;
        selectedTripSlotLabel = null;
      });
      return;
    }

    final d = _cubit.preferredDate;
    final dateStr =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    setState(() {
      tripConfigLoading = true;
      tripConfigError = null;
    });

    try {
      final repo = trips_di.sl<TripsRepository>();
      final cfg = await repo.getTripConfig(
        branchId: branchId,
        preferredDate: dateStr,
      );
      if (!mounted) return;
      _cubit.applyTripConfig(cfg);
      _studentsCountController.text = _cubit.studentsCount.toString();
      final slots = cfg['timeSlots'];
      final list = slots is List
          ? slots.map((e) => e.toString()).toList()
          : <String>[];
      setState(() {
        tripConfig = cfg;
        tripTimeSlots = list;
        tripConfigLoading = false;
        if (selectedTripSlotLabel != null &&
            !tripTimeSlots.contains(selectedTripSlotLabel)) {
          selectedTripSlotLabel = null;
          _cubit.updatePreferredTime(null);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        tripConfigLoading = false;
        tripConfigError = e.toString();
        tripTimeSlots = [];
      });
    }
  }

  void _onTripSlotSelected(String label) {
    HapticFeedback.selectionClick();
    setState(() {
      selectedTripSlotLabel = label;
    });
    _cubit.updatePreferredTime(label);
    _cubit.updateDurationHours(_durationHoursFromTripSlotLabel(label));
  }

  List<Map<String, dynamic>> get _tripAddonCatalog {
    final raw = tripConfig['addOns'];
    if (raw is! List) return [];
    final items = raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return filterAddOnsForScope(items, AddOnScope.schoolTrip);
  }

  void _bumpTripAddonQuantity(String id, int delta) {
    HapticFeedback.selectionClick();
    final cur = tripAddonQtyById[id] ?? 0;
    final next = (cur + delta).clamp(0, 99);
    setState(() {
      if (next <= 0) {
        tripAddonQtyById.remove(id);
      } else {
        tripAddonQtyById[id] = next;
      }
    });
    _syncTripAddonsFromUi();
  }

  void _syncTripAddonsFromUi() {
    for (final item in _tripAddonCatalog) {
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      _cubit.removeAddon(id);
    }
    for (final item in _tripAddonCatalog) {
      final id = item['id']?.toString() ?? '';
      final qty = tripAddonQtyById[id] ?? 0;
      if (qty <= 0 || id.isEmpty) continue;
      final name = item['name']?.toString() ?? '';
      final priceVal = item['price'];
      final price = priceVal is int
          ? priceVal
          : (priceVal is num
                ? priceVal.toInt()
                : int.tryParse(priceVal?.toString() ?? '0') ?? 0);
      _cubit.addAddon(
        TripAddOnEntity(id: id, name: name, price: price, quantity: qty),
      );
    }
  }

  double _addonsTotal() {
    double total = 0;
    for (final item in _tripAddonCatalog) {
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final qty = tripAddonQtyById[id] ?? 0;
      if (qty <= 0) continue;
      final priceVal = item['price'];
      final price = priceVal is num
          ? priceVal.toDouble()
          : double.tryParse(priceVal?.toString() ?? '0') ?? 0;
      total += price * qty;
    }
    return total;
  }

  double _ticketsTotal() {
    return _cubit.studentsCount * _cubit.ticketPricePerStudent;
  }

  double _grossTotal() {
    return _ticketsTotal() + _addonsTotal();
  }

  double _grandTotal() {
    final net = _grossTotal() - _couponDiscount;
    return net < 0 ? 0 : net;
  }

  double _depositAmount() {
    return _grandTotal() * (_cubit.depositPercent / 100);
  }

  String _money(double value) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  bool get _sharedHallSettled =>
      !_cubit.needsSharedHallConsent || _cubit.sharedHallAccepted;

  bool _canProceedFromStep(int step) {
    switch (step) {
      case 0:
        return _cubit.schoolName.isNotEmpty &&
            _cubit.selectedBranchId != null &&
            _cubit.selectedBranchId!.isNotEmpty &&
            selectedTripSlotLabel != null &&
            _cubit.studentsCount >= _cubit.minimumStudentsForCreate &&
            _sharedHallSettled;
      case 1:
        return true;
      default:
        return false;
    }
  }

  bool _isAllDataComplete() {
    return _cubit.schoolName.isNotEmpty &&
        _cubit.selectedBranchId != null &&
        _cubit.selectedBranchId!.isNotEmpty &&
        selectedTripSlotLabel != null &&
        _cubit.studentsCount >= _cubit.minimumStudentsForCreate &&
        _sharedHallSettled &&
        !tripConfigLoading;
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1 && _canProceedFromStep(_currentStep)) {
      HapticFeedback.mediumImpact();
      setState(() => _currentStep++);
      _stepController.reset();
      _stepController.forward();
      _scrollToTop();
      if (_currentStep == 1) {
        if (_cubit.selectedBranchId != null &&
            _cubit.selectedBranchId!.isNotEmpty &&
            tripTimeSlots.isEmpty &&
            !tripConfigLoading) {
          _fetchTripConfig();
        }
      }
    } else {
      setState(() {});
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      HapticFeedback.lightImpact();
      setState(() => _currentStep--);
      _stepController.reset();
      _stepController.forward();
      _scrollToTop();
    }
  }

  String _getStepTitle(int step) {
    switch (step) {
      case 0:
        return 'trip_details'.tr();
      case 1:
        return 'trip_summary'.tr();
      default:
        return '';
    }
  }

  String get _branchLabel {
    final id = _cubit.selectedBranchId;
    if (id == null || id.isEmpty) {
      return 'branch_not_available_for_request'.tr();
    }
    if (isLoadingBranches) return '...';
    return _getBranchName(id);
  }

  String _slotText(String slot) => formatEventTimeSlotRange12h(slot, 'en');

  InputDecoration _fieldDecoration({required String hint, IconData? icon}) {
    OutlineInputBorder border(Color color, [double width = 1.5]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: _brown.withValues(alpha: 0.6),
        fontWeight: FontWeight.w600,
      ),
      prefixIcon: icon == null ? null : Icon(icon, color: _ember.first),
      filled: true,
      fillColor: _cream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(_peach),
      enabledBorder: border(_peach),
      focusedBorder: border(_ember.first, 2),
      errorBorder: border(AppColors.errorColor),
      focusedErrorBorder: border(AppColors.errorColor, 2),
      errorMaxLines: 3,
    );
  }

  /// Back button, title and the "route" card: the branch is the trip's fixed
  /// destination and a bus drives between the two steps.
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        children: [
          Row(
            children: [
              _RoundButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text(
                  'create_trip_request'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
          const SizedBox(height: 14),
          _buildRouteCard(),
        ],
      ),
    );
  }

  Widget _buildRouteCard() {
    final available =
        _cubit.selectedBranchId != null && _cubit.selectedBranchId!.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _ember,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.3),
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          PositionedDirectional(
            start: -40,
            bottom: -50,
            child: _Bubble(size: 130),
          ),
          PositionedDirectional(end: 70, top: -24, child: _Bubble(size: 56)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'trip_destination'.tr(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _branchLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: available ? 19 : 14,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                available ? Iconsax.lock_1 : Iconsax.warning_2,
                                size: 15,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: _sun,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: const Icon(Iconsax.bus, color: _ink, size: 26),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: -2, end: 2, duration: 600.ms),
                  ],
                ),
                const SizedBox(height: 16),
                _buildRoad(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoad() {
    final atEnd = _currentStep >= _totalSteps - 1;
    Widget stop(int index) {
      final reached = index <= _currentStep;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: reached ? Colors.white : Colors.transparent,
          border: Border.all(color: Colors.white, width: 2.5),
        ),
      );
    }

    Widget label(int index) {
      final active = index == _currentStep;
      return Text(
        _getStepTitle(index),
        style: TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 12,
          fontWeight: active ? FontWeight.w900 : FontWeight.w600,
          color: Colors.white.withValues(alpha: active ? 1 : 0.7),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 32,
          child: Row(
            children: [
              stop(0),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _DashPainter(
                          color: Colors.white.withValues(alpha: 0.7),
                          axis: Axis.horizontal,
                        ),
                      ),
                    ),
                    AnimatedAlign(
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeInOutCubic,
                      alignment: atEnd
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _sun, width: 2.5),
                        ),
                        child: Icon(Iconsax.bus5, size: 16, color: _ember.last),
                      ),
                    ),
                  ],
                ),
              ),
              stop(1),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [label(0), label(1)],
        ),
      ],
    );
  }

  /// One numbered stop on the dashed route that runs down the form.
  Widget _buildStop({
    required int number,
    required IconData icon,
    required String title,
    String? subtitle,
    required Widget child,
    bool last = false,
  }) {
    return Stack(
      children: [
        if (!last)
          PositionedDirectional(
            start: 16,
            top: 36,
            bottom: 0,
            child: CustomPaint(
              size: const Size(2, double.infinity),
              painter: _DashPainter(color: _peach, axis: Axis.vertical),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _sun,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: _sun.withValues(alpha: 0.5),
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: _ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _peach, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: _peach, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 20, color: _ember.first),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _brown,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      child,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepContent() {
    return AnimatedBuilder(
      animation: _stepController,
      builder: (context, _) {
        final slideOffset =
            Tween<Offset>(
              begin: const Offset(0.08, 0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: _stepController,
                curve: Curves.easeOutQuart,
              ),
            );
        final fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
          CurvedAnimation(parent: _stepController, curve: Curves.easeOutQuart),
        );

        return SlideTransition(
          position: slideOffset,
          child: FadeTransition(
            opacity: fadeAnimation,
            child: _buildCurrentStep(),
          ),
        );
      },
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return Column(
          children:
              [
                    _buildSchoolStop(),
                    _buildScheduleStop(),
                    _buildStudentsStop(),
                    _buildAddOnsStop(),
                    _buildPaymentStop(),
                    _buildNotesStop(),
                  ]
                  .animate(interval: 60.ms)
                  .fadeIn(duration: 350.ms)
                  .slideY(begin: 0.06, curve: Curves.easeOutCubic),
        );
      case 1:
        return _buildTripSummary();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: MultiBlocListener(
        listeners: [
          BlocListener<CreateTripRequestCubit, CreateTripRequestState>(
            // React to a new payment intent / result once, not to every emit
            // that still carries the same paymentId.
            listenWhen: (previous, current) =>
                previous.paymentId != current.paymentId ||
                previous.requestId != current.requestId ||
                previous.errorMessage != current.errorMessage,
            listener: (context, state) {
              if (state.errorMessage != null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
              } else if (state.paymentId != null && state.requestId == null) {
                // Pay-First: redirect to Moyasar to complete payment or confirm wallet
                HapticFeedback.mediumImpact();
                final paymentAmount = state.paymentAmount ?? 0.0;
                final paymentId = state.paymentId!;
                final method = state.paymentMethod;

                if (method == 'wallet') {
                  if (_walletConfirmationStarted) return;
                  _walletConfirmationStarted = true;
                  _confirmWalletPayment(context, paymentId);
                  return;
                }

                try {
                  payments_di.initPayments();
                } catch (_) {}
                Navigator.of(context)
                    .push<Object?>(
                      MaterialPageRoute<Object?>(
                        builder: (_) => _TripMoyasarPaymentPage(
                          paymentId: paymentId,
                          amount: paymentAmount,
                          tripPayload: state.tripPayload ?? {},
                        ),
                      ),
                    )
                    .then((value) {
                      if (!context.mounted) return;
                      final ok = value == true || value is String;
                      if (!ok) return;
                      final String? tripRequestId = value is String
                          ? value
                          : null;
                      _showSuccessAndPop(
                        context,
                        paymentId,
                        tripRequestId: tripRequestId,
                      );
                    });
              } else if (state.requestId != null) {
                HapticFeedback.heavyImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(
                          Iconsax.tick_circle,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('request_created_successfully'.tr()),
                        ),
                      ],
                    ),
                    backgroundColor: AppColors.successColor,
                  ),
                );
                Navigator.pop(context, state.requestId);
              }
            },
          ),
        ],
        child: BlocBuilder<CreateTripRequestCubit, CreateTripRequestState>(
          builder: (context, state) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: Scaffold(
                backgroundColor: _cream,
                body: SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      children: [
                        _buildHeader(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Form(
                            key: _formKey,
                            child: _buildStepContent(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                bottomNavigationBar: _buildBottomBar(state.isSubmitting),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomBar(bool isSubmitting) {
    final canProceed = _canProceedFromStep(_currentStep);
    final isLastStep = _currentStep == _totalSteps - 1;
    final canSubmit = isLastStep ? _isAllDataComplete() : canProceed;
    final enabled = canSubmit && !isSubmitting;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: _brown.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_currentStep > 0) ...[
              _RoundButton(
                icon: Icons.arrow_back_rounded,
                size: 56,
                onTap: isSubmitting ? null : _previousStep,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: GestureDetector(
                onTap: enabled ? (isLastStep ? _submit : _nextStep) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: enabled
                        ? const LinearGradient(colors: _ember)
                        : null,
                    color: enabled ? null : const Color(0xFFF1E4D6),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: enabled
                        ? [
                            BoxShadow(
                              color: _ember.last.withValues(alpha: 0.35),
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: isSubmitting
                      ? const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Row(
                          children: [
                            const SizedBox(width: 48),
                            Expanded(
                              child: Text(
                                isLastStep
                                    ? 'pay_and_send_request'.tr()
                                    : 'review_request'.tr(),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: enabled
                                      ? Colors.white
                                      : _brown.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: enabled
                                    ? Colors.white.withValues(alpha: 0.25)
                                    : Colors.white.withValues(alpha: 0.6),
                              ),
                              child: Icon(
                                isLastStep ? Iconsax.wallet_3 : Iconsax.bus,
                                size: 19,
                                color: enabled
                                    ? Colors.white
                                    : _brown.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSchoolStop() {
    return _buildStop(
      number: 1,
      icon: Iconsax.teacher,
      title: 'school_details'.tr(),
      subtitle: 'enter_school_name_hint'.tr(),
      child: TextFormField(
        controller: _schoolNameController,
        style: const TextStyle(fontWeight: FontWeight.w800, color: _ink),
        decoration: _fieldDecoration(
          hint: 'school_name'.tr(),
          icon: Iconsax.teacher,
        ),
        onChanged: (value) {
          _cubit.updateSchoolName(value);
          setState(() {});
        },
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'provide_school_name'.tr();
          }
          return null;
        },
      ),
    );
  }

  static const _weekdaysAr = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  static const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _weekdayName(DateTime d) {
    final names = context.locale.languageCode == 'ar'
        ? _weekdaysAr
        : _weekdaysEn;
    return names[d.weekday - 1];
  }

  DateTime get _tomorrow {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  }

  void _onDatePicked(DateTime picked) {
    HapticFeedback.selectionClick();
    _cubit.updatePreferredDate(picked);
    setState(() {
      selectedTripSlotLabel = null;
      _cubit.updatePreferredTime(null);
    });
    if (_cubit.selectedBranchId != null &&
        _cubit.selectedBranchId!.isNotEmpty) {
      _fetchTripConfig();
    } else {
      setState(() => tripTimeSlots = []);
    }
  }

  Future<void> _openCalendar() async {
    HapticFeedback.selectionClick();
    final tomorrow = _tomorrow;
    var initial = _cubit.preferredDate;
    if (initial.isBefore(tomorrow)) initial = tomorrow;
    final picked = await showDatePicker(
      context: context,
      firstDate: tomorrow,
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: initial,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _ember.last,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _ink,
            ),
            datePickerTheme: DatePickerThemeData(
              headerBackgroundColor: _ember.first,
              headerForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) _onDatePicked(picked);
  }

  Widget _buildScheduleStop() {
    return _buildStop(
      number: 2,
      icon: Iconsax.calendar_1,
      title: 'trip_schedule'.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDayStrip(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'booking_step_date_time'.tr(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _brown,
                  ),
                ),
              ),
              if (_cubit.durationHours != null && tripTimeSlots.isNotEmpty)
                _Pill(
                  icon: Iconsax.timer_1,
                  text: '${_cubit.durationHours} ${'hours'.tr()}',
                ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(
              key: ValueKey(
                '${_cubit.preferredDate}-$tripConfigLoading-'
                '${tripTimeSlots.length}-$tripConfigError',
              ),
              child: _buildSlotsArea(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotsArea() {
    if (tripConfigLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: _ember.first,
          ),
        ),
      );
    }
    if (tripConfigError != null) {
      return _NoticeBox(
        icon: Iconsax.warning_2,
        color: AppColors.errorColor,
        text: tripConfigError!,
      );
    }
    if (tripTimeSlots.isEmpty) {
      return _NoticeBox(
        icon: Iconsax.calendar_remove,
        color: _brown,
        text: 'no_slots_available_for_date'.tr(),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < tripTimeSlots.length; i++)
              SizedBox(width: w, child: _buildSlotTile(tripTimeSlots[i]))
                  .animate()
                  .fadeIn(delay: (60 * i).ms, duration: 250.ms)
                  .scaleXY(
                    begin: 0.9,
                    end: 1,
                    delay: (60 * i).ms,
                    duration: 350.ms,
                    curve: Curves.easeOutBack,
                  ),
          ],
        );
      },
    );
  }

  /// Two weeks of tappable days, then a button for any other date.
  Widget _buildDayStrip() {
    final tomorrow = _tomorrow;
    final selected = _cubit.preferredDate;
    final days = List.generate(14, (i) => tomorrow.add(Duration(days: i)));
    final inStrip = days.any((d) => DateUtils.isSameDay(d, selected));

    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          // A date picked from the calendar outside the strip leads it.
          if (!inStrip) ...[
            _buildDayChip(selected, true),
            const SizedBox(width: 8),
          ],
          for (final d in days) ...[
            _buildDayChip(d, DateUtils.isSameDay(d, selected)),
            const SizedBox(width: 8),
          ],
          GestureDetector(
            onTap: _openCalendar,
            child: Container(
              width: 64,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Iconsax.calendar_add, color: _ember.first, size: 22),
                  const SizedBox(height: 6),
                  Text(
                    'select_date'.tr(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: _brown,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayChip(DateTime day, bool selected) {
    return GestureDetector(
      onTap: selected ? null : () => _onDatePicked(day),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        width: 64,
        margin: EdgeInsets.only(
          top: selected ? 0 : 6,
          bottom: selected ? 6 : 0,
        ),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _ember,
                )
              : null,
          color: selected ? null : _cream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Colors.transparent : _peach,
            width: 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.35),
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _weekdayName(day),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white.withValues(alpha: 0.9) : _brown,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1.1,
                color: selected ? Colors.white : _ink,
              ),
            ),
            Text(
              DateFormat('MMM', 'en').format(day).toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: selected ? _sun : _ember.first,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlotTile(String label) {
    final selected = selectedTripSlotLabel == label;
    final parts = _slotText(label).split(RegExp(r'\s*[-–—]\s*'));
    final start = parts.first.trim();
    final end = parts.length > 1 ? parts.last.trim() : '';
    final morning = start.endsWith('AM');
    final iconColor = morning
        ? const Color(0xFFE08A00)
        : const Color(0xFF7C4DFF);

    return GestureDetector(
      onTap: () => _onTripSlotSelected(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _ember,
                )
              : null,
          color: selected ? null : _cream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? Colors.transparent : _peach,
            width: 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    morning ? Iconsax.sun_1 : Iconsax.sun_fog,
                    size: 17,
                    color: selected ? Colors.white : iconColor,
                  ),
                ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('on'),
                          color: Colors.white,
                          size: 22,
                        )
                      : const Icon(
                          Icons.circle_outlined,
                          key: ValueKey('off'),
                          color: _peach,
                          size: 22,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              start,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: selected ? Colors.white : _ink,
                height: 1.1,
              ),
            ),
            if (end.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                '${'slot_until'.tr()} $_ltrStart$end$_ltrEnd',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.9)
                      : _brown,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _setStudentsCount(int value) {
    HapticFeedback.selectionClick();
    final next = value.clamp(0, 9999);
    _studentsCountController.text = '$next';
    _cubit.updateStudentsCount(next);
    setState(() {});
  }

  Widget _buildStudentsStop() {
    final count = _cubit.studentsCount;
    final min = _cubit.minimumStudentsForCreate;
    final enough = count >= min;
    return _buildStop(
      number: 3,
      icon: Iconsax.profile_2user,
      title: 'students_count'.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StepperButton(
                  icon: Iconsax.minus,
                  filled: false,
                  onTap: count > 0 ? () => _setStudentsCount(count - 1) : null,
                ),
                Expanded(
                  child: TextFormField(
                    controller: _studentsCountController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                      height: 1.1,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                      errorMaxLines: 3,
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val) ?? 0;
                      _cubit.updateStudentsCount(parsed);
                      setState(() {});
                    },
                    validator: (val) {
                      final parsed = int.tryParse(val ?? '') ?? 0;
                      if (parsed < min) {
                        return tr(
                          'trip_min_students_error',
                          args: [min.toString()],
                        );
                      }
                      return null;
                    },
                  ),
                ),
                _StepperButton(
                  icon: Iconsax.add,
                  filled: true,
                  onTap: () => _setStudentsCount(count + 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Pill(
              icon: enough ? Iconsax.tick_circle : Iconsax.info_circle,
              text: tr('trip_min_students_note', args: [min.toString()]),
              color: enough ? AppColors.successColor : _ember.last,
            ),
          ),
          if (enough && _cubit.needsSharedHallConsent) ...[
            const SizedBox(height: 12),
            _buildSharedHallConsent(),
          ],
          const SizedBox(height: 12),
          // Fare: price per student times the head count.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _sun.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _sun.withValues(alpha: 0.6),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _sun,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Iconsax.ticket, size: 20, color: _ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          'trip_price_per_student_value',
                          args: [_money(_cubit.ticketPricePerStudent)],
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _brown,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr(
                          'trip_tickets_total_value',
                          args: [_money(_ticketsTotal())],
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Smaller trips are not private: the school must agree before paying.
  Widget _buildSharedHallConsent() {
    return Material(
      color: _ember.first.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: _ember.first, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: CheckboxListTile(
        value: _cubit.sharedHallAccepted,
        onChanged: (v) =>
            setState(() => _cubit.sharedHallAccepted = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: _ember.first,
        title: Text(
          'trip_shared_hall_warning'.tr(
            args: ['${_cubit.exclusiveStudents}'],
          ),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: _ink,
            height: 1.5,
          ),
        ),
        subtitle: Text(
          'trip_shared_hall_accept'.tr(),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _brown,
          ),
        ),
      ),
    );
  }

  Widget _buildAddOnsStop() {
    final catalog = _tripAddonCatalog;
    return _buildStop(
      number: 4,
      icon: Iconsax.category,
      title: 'trip_addons'.tr(),
      subtitle: 'trip_addons_hint'.tr(),
      child: catalog.isEmpty
          ? _NoticeBox(
              icon: Iconsax.box_1,
              color: _brown,
              text: 'no_addons_selected'.tr(),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in catalog) _buildAddonTile(item),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'trip_addons_total'.tr(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _brown,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_money(_addonsTotal())} ${'riyal'.tr()}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: _ember.last,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAddonTile(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? '';
    final name = item['name']?.toString() ?? id;
    final priceVal = item['price'];
    final price = priceVal is int
        ? priceVal
        : (priceVal is num
              ? priceVal.toInt()
              : int.tryParse(priceVal?.toString() ?? '0') ?? 0);
    final qty = tripAddonQtyById[id] ?? 0;
    final description = item['description']?.toString();
    final hasQty = qty > 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasQty ? _sun.withValues(alpha: 0.12) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: hasQty ? _sun : _peach, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$price ${'riyal'.tr()}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                if (description != null && description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: _brown.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                if (hasQty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      tr(
                        'trip_item_total_value',
                        args: [_money((price * qty).toDouble())],
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: _ember.last,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StepperButton(
            icon: Iconsax.minus,
            filled: false,
            small: true,
            onTap: hasQty ? () => _bumpTripAddonQuantity(id, -1) : null,
          ),
          SizedBox(
            width: 32,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: hasQty ? _ink : _brown.withValues(alpha: 0.6),
              ),
            ),
          ),
          _StepperButton(
            icon: Iconsax.add,
            filled: true,
            small: true,
            onTap: id.isEmpty ? null : () => _bumpTripAddonQuantity(id, 1),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStop() {
    return _buildStop(
      number: 5,
      icon: Iconsax.wallet,
      title: 'trip_payment_option'.tr(),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _buildPaymentOption(
                value: 'full',
                label: 'trip_pay_full'.tr(),
                subtitle: tr(
                  'trip_grand_total_value',
                  args: [_money(_grandTotal())],
                ),
                icon: Iconsax.wallet_check,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPaymentOption(
                value: 'deposit',
                label: 'trip_pay_deposit'.tr(),
                subtitle: tr(
                  'trip_deposit_amount_value',
                  args: [
                    _money(_cubit.depositPercent),
                    _money(_depositAmount()),
                  ],
                ),
                icon: Iconsax.wallet_money,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentOption({
    required String value,
    required String label,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _cubit.paymentOption == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _cubit.updatePaymentOption(value);
        setState(() {});
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _ember,
                )
              : null,
          color: isSelected ? null : _cream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : _peach,
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isSelected ? Colors.white : _ember.first,
                  ),
                ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: isSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('on'),
                          color: Colors.white,
                          size: 22,
                        )
                      : const Icon(
                          Icons.circle_outlined,
                          key: ValueKey('off'),
                          color: _peach,
                          size: 22,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isSelected ? Colors.white : _ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.9)
                    : _brown,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesStop() {
    return _buildStop(
      number: 6,
      icon: Iconsax.note_2,
      title: 'additional_notes'.tr(),
      last: true,
      child: TextFormField(
        controller: _specialRequestController,
        style: const TextStyle(fontWeight: FontWeight.w600, color: _ink),
        decoration: _fieldDecoration(hint: 'special_requirements_hint'.tr()),
        maxLines: null,
        minLines: 3,
        onChanged: (value) {
          _cubit.updateSpecialRequirements(value);
          setState(() {});
        },
      ),
    );
  }

  /// Summary styled as a boarding pass: school → branch, trip facts, fare.
  Widget _buildTripSummary() {
    final ticketsTotal = _ticketsTotal();
    final addonsTotal = _addonsTotal();
    final grandTotal = _grandTotal();
    final depositAmount = _depositAmount();

    return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [BoxShadow(color: _peach, offset: Offset(0, 6))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _ember,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Iconsax.ticket5, color: _sun, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'trip_summary'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _PassEnd(
                            label: 'school_name'.tr(),
                            value: _cubit.schoolName.isEmpty
                                ? '-'
                                : _cubit.schoolName,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _sun,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                            ),
                            child: const Icon(
                              Iconsax.bus,
                              color: _ink,
                              size: 22,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _PassEnd(
                            label: 'trip_destination'.tr(),
                            value: _branchLabel,
                            end: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const _Perforation(),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _PassFact(
                            icon: Iconsax.calendar_1,
                            label: 'preferred_date'.tr(),
                            value: DateFormat(
                              'yyyy/MM/dd',
                            ).format(_cubit.preferredDate),
                            ltr: true,
                          ),
                        ),
                        Expanded(
                          child: _PassFact(
                            icon: Iconsax.clock,
                            label: 'booking_step_date_time'.tr(),
                            value: selectedTripSlotLabel == null
                                ? '-'
                                : _slotText(selectedTripSlotLabel!),
                            ltr: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _PassFact(
                            icon: Iconsax.profile_2user,
                            label: 'students_count'.tr(),
                            value: '${_cubit.studentsCount} ${'persons'.tr()}',
                          ),
                        ),
                        Expanded(
                          child: _PassFact(
                            icon: Iconsax.timer_1,
                            label: 'duration'.tr(),
                            value: _cubit.durationHours == null
                                ? '-'
                                : '${_cubit.durationHours} ${'hours'.tr()}',
                          ),
                        ),
                      ],
                    ),
                    if (_cubit.addOns.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'selected_addons'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _brown,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final addon in _cubit.addOns)
                            _Pill(
                              icon: Iconsax.box_1,
                              text: '${addon.name} ×${addon.quantity}',
                            ),
                        ],
                      ),
                    ],
                    if (_cubit.specialRequirements != null &&
                        _cubit.specialRequirements!.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _PassFact(
                        icon: Iconsax.note_21,
                        label: 'additional_notes'.tr(),
                        value: _cubit.specialRequirements!,
                        multiline: true,
                      ),
                    ],
                  ],
                ),
              ),
              const _Perforation(),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildFareRow(
                      'trip_price_per_student'.tr(),
                      '${_money(_cubit.ticketPricePerStudent)} ${'riyal'.tr()}',
                    ),
                    _buildFareRow(
                      'trip_tickets_total'.tr(),
                      '${_money(ticketsTotal)} ${'riyal'.tr()}',
                    ),
                    if (addonsTotal > 0)
                      _buildFareRow(
                        'trip_addons_total'.tr(),
                        '${_money(addonsTotal)} ${'riyal'.tr()}',
                      ),
                    if (_couponDiscount > 0)
                      _buildFareRow(
                        'coupon_discount'.tr(),
                        '- ${_money(_couponDiscount)} ${'riyal'.tr()}',
                        color: AppColors.successColor,
                      ),
                    const SizedBox(height: 10),
                    CouponField(
                      amount: _grossTotal(),
                      branchId: _cubit.selectedBranchId,
                      productType: 'trip',
                      onChanged: (result) {
                        setState(() {
                          _cubit.couponCode = result?.code;
                          _couponDiscount = result?.discount ?? 0;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    RewardChoiceCard(
                      branchId: _cubit.selectedBranchId,
                      productType: 'trip',
                      quantity: 1,
                      amount: _grossTotal() - _couponDiscount,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: _ink,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'trip_grand_total'.tr(),
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            '${_money(grandTotal)} ${'riyal'.tr()}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: _sun,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_cubit.paymentOption == 'deposit') ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _sun.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _sun, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Iconsax.wallet_money,
                              size: 18,
                              color: _ink,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                tr(
                                  'trip_deposit_with_percent',
                                  args: [_money(_cubit.depositPercent)],
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                ),
                              ),
                            ),
                            Text(
                              '${_money(depositAmount)} ${'riyal'.tr()}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 350.ms)
        .scaleXY(
          begin: 0.96,
          end: 1,
          duration: 450.ms,
          curve: Curves.easeOutBack,
        );
  }

  Widget _buildFareRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _brown,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color ?? _ink,
            ),
          ),
        ],
      ),
    );
  }

  String _getBranchName(String branchId) {
    final branch = availableBranches.firstWhere(
      (b) => b['id'] == branchId,
      orElse: () => {
        'nameAr': 'unknown_branch'.tr(),
        'nameEn': 'unknown_branch_en'.tr(),
      },
    );
    return (branch['name_ar'] ?? branch['nameAr'] ?? 'unknown_branch'.tr())
        .toString();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      _syncTripAddonsFromUi();
      LoginGate.requireLogin(context, () => _showPaymentMethodSheet(context));
    }
  }

  void _showPaymentMethodSheet(BuildContext pageContext) {
    final total = _cubit.paymentOption == 'deposit'
        ? _depositAmount()
        : _grandTotal();
    final authState = pageContext.read<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : null;
    final walletBalance = user?.wallet?.balance ?? 0.0;
    final hasEnoughBalance = walletBalance >= total;

    showModalBottomSheet(
      context: pageContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'select_payment_method'.tr(),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 24),
            BlocProvider(
              create: (_) {
                final cubit = wallet_di.sl<WalletCubit>();
                if (cubit.state is WalletInitial) {
                  cubit.loadWallet();
                }
                return cubit;
              },
              child: BlocBuilder<WalletCubit, WalletState>(
                builder: (_, walletState) {
                  double currentBalance = walletBalance;
                  bool currentHasEnough = hasEnoughBalance;

                  if (walletState is WalletLoaded) {
                    currentBalance = walletState.wallet.balance;
                    currentHasEnough = currentBalance >= total;
                  }

                  return Column(
                    children: [
                      _buildPaymentMethodTile(
                        icon: Iconsax.card,
                        iconColor: const Color(0xFF3B82F6),
                        title: 'credit_card'.tr(),
                        subtitle: 'visa_mastercard'.tr(),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _processSubmit('credit_card');
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildPaymentMethodTile(
                        icon: Iconsax.wallet_3,
                        iconColor: AppColors.luxuryGold,
                        title: 'pay_with_wallet'.tr(),
                        subtitle: currentHasEnough
                            ? '${'wallet_balance'.tr()}: ${formatWalletMoney(currentBalance, 'currency'.tr())}'
                            : 'insufficient_balance'.tr(),
                        enabled: currentHasEnough,
                        onTap: currentHasEnough
                            ? () {
                                Navigator.pop(sheetContext);
                                _processSubmit('wallet');
                              }
                            : null,
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _processSubmit(String method) {
    _cubit.updatePaymentMethod(method);
    _cubit.initiatePayFirstRequest();
  }

  Widget _buildPaymentMethodTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap?.call();
            }
          : null,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : _cream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: enabled ? _peach : _peach),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: enabled ? 0.12 : 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 22,
                color: enabled ? iconColor : const Color(0xFFCBD5E1),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: enabled ? _ink : _brown,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: enabled ? _brown : const Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 20,
              color: enabled ? _brown : const Color(0xFFCBD5E1),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessAndPop(
    BuildContext context,
    String paymentId, {
    String? tripRequestId,
  }) {
    if (_navigatedToPaymentSuccess) return;
    _navigatedToPaymentSuccess = true;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.paymentSuccess,
      (route) => route.isFirst,
      arguments: {
        'paymentId': paymentId,
        if (tripRequestId != null) 'tripRequestId': tripRequestId,
      },
    );
  }

  Future<void> _confirmWalletPayment(
    BuildContext context,
    String paymentId,
  ) async {
    try {
      payments_di.initPayments();
      final useCase = payments_di.sl<ConfirmPaymentUseCase>();
      final confirm = await useCase(paymentId: paymentId);
      if (!context.mounted) return;
      if (confirm.success) {
        _showSuccessAndPop(
          context,
          paymentId,
          tripRequestId: confirm.tripRequestId,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              confirmFailureMessage(confirm, 'payment_failed_title'.tr()),
            ),
            backgroundColor: confirm.outcomeUnknown
                ? AppColors.warningColor
                : AppColors.errorColor,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.errorColor,
        ),
      );
    } finally {
      // Never reset before, so after one failure the wallet button did nothing.
      _walletConfirmationStarted = false;
    }
  }
}

class _TripMoyasarPaymentPage extends StatelessWidget {
  final String paymentId;
  final double amount;
  final Map<String, dynamic> tripPayload;

  const _TripMoyasarPaymentPage({
    required this.paymentId,
    required this.amount,
    required this.tripPayload,
  });

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'School trip booking',
      metadata: {'flow': 'trip_request_pay_first', 'paymentId': paymentId},
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('pay_trip_booking'.tr()),
        backgroundColor: AppColors.surfaceColor,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConfirmedMoyasarCheckout(
            config: paymentConfig,
            applePayTitle: 'apple_pay'.tr(),
            confirmCharge: (chargeId) {
              try {
                payments_di.initPayments();
              } catch (_) {}
              return payments_di.sl<ConfirmPaymentUseCase>()(
                paymentId: paymentId,
                chargeId: chargeId,
              );
            },
            successResult: (confirm) => confirm.tripRequestId ?? true,
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, this.onTap, this.size = 44});

  final IconData icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: _peach, width: 1.5),
          boxShadow: const [BoxShadow(color: _peach, offset: Offset(0, 3))],
        ),
        // Material arrows mirror themselves in RTL.
        child: Icon(icon, color: _ink, size: 20),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.12),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter({required this.color, required this.axis});

  final Color color;
  final Axis axis;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const dash = 6.0;
    const gap = 6.0;
    if (axis == Axis.horizontal) {
      final y = size.height / 2;
      for (var x = 4.0; x < size.width - 4; x += dash + gap) {
        canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
      }
    } else {
      final x = size.width / 2;
      for (var y = 0.0; y < size.height; y += dash + gap) {
        canvas.drawLine(Offset(x, y), Offset(x, y + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.color != color || old.axis != axis;
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? _brown;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.filled,
    required this.onTap,
    this.small = false,
  });

  final IconData icon;
  final bool filled;
  final VoidCallback? onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final side = small ? 32.0 : 44.0;
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.4,
        child: Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            gradient: filled ? const LinearGradient(colors: _ember) : null,
            color: filled ? null : Colors.white,
            borderRadius: BorderRadius.circular(small ? 10 : 14),
            border: filled ? null : Border.all(color: _peach, width: 1.5),
          ),
          child: Icon(
            icon,
            size: small ? 15 : 18,
            color: filled ? Colors.white : _ink,
          ),
        ),
      ),
    );
  }
}

/// One end of the boarding pass route (school or branch).
class _PassEnd extends StatelessWidget {
  const _PassEnd({required this.label, required this.value, this.end = false});

  final String label;
  final String value;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final align = end ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final textAlign = end ? TextAlign.end : TextAlign.start;
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          textAlign: textAlign,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

class _PassFact extends StatelessWidget {
  const _PassFact({
    required this.icon,
    required this.label,
    required this.value,
    this.ltr = false,
    this.multiline = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool ltr;
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _cream,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: _ember.first),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _brown,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                textDirection: ltr ? TextDirection.ltr : null,
                textAlign: TextAlign.start,
                maxLines: multiline ? null : 1,
                overflow: multiline ? null : TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dashed tear line with half-circle notches cut into both edges.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            left: 20,
            right: 20,
            child: CustomPaint(
              painter: _DashPainter(color: _peach, axis: Axis.horizontal),
            ),
          ),
          const Positioned(left: -13, top: 0, child: _Notch()),
          const Positioned(right: -13, top: 0, child: _Notch()),
        ],
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: const BoxDecoration(color: _cream, shape: BoxShape.circle),
    );
  }
}
