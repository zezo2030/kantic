// Create Event Request Page - Step-based Wizard
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';

import '../../../auth/di/auth_injection.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../branches/data/branches_api.dart';
import '../../../branches/data/branches_repository.dart';
import '../../../home/data/models/branch_model.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/utils/addon_scope_filter.dart';
import '../../../../core/utils/event_time_slot_display.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/coupon_field.dart';
import '../../../../core/widgets/reward_offer.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../payments/domain/usecases/confirm_payment_usecase.dart';
import '../../../payments/presentation/widgets/moyasar_checkout_view.dart';
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../../../core/utils/wallet_amount_format.dart';
import '../../domain/entities/event_package.dart';
import '../cubit/event_request_cubit.dart';
import '../cubit/event_request_state.dart';
import '../widgets/event_package_tile.dart';
import 'event_request_details_page.dart';
import '../../../../core/navigation/login_gate.dart';

// Playful palette shared with the home and branch screens.
const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = Color(0xFFFFF6EC);
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

// Left-to-right isolate (U+2066 … U+2069) for Latin text inside RTL lines.
final _ltrStart = String.fromCharCode(0x2066);
final _ltrEnd = String.fromCharCode(0x2069);

const List<String> _kPrivateEventTimeSlots = [
  '16:00-18:00',
  '19:00-21:00',
  '22:00-00:00',
];

class CreateEventRequestPage extends StatelessWidget {
  final String? branchId;

  const CreateEventRequestPage({super.key, this.branchId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<EventRequestCubit>(),
      child: _CreateEventRequestWizardBody(branchId: branchId),
    );
  }
}

class _CreateEventRequestWizardBody extends StatefulWidget {
  final String? branchId;

  const _CreateEventRequestWizardBody({this.branchId});

  @override
  State<_CreateEventRequestWizardBody> createState() =>
      _CreateEventRequestWizardBodyState();
}

class _CreateEventRequestWizardBodyState
    extends State<_CreateEventRequestWizardBody> {
  int _currentStep = 0;
  final int _totalSteps = 2;

  late final EventRequestCubit _cubit;
  final _formKey = GlobalKey<FormState>();
  String? _notes;
  List<BranchModel> _branches = [];
  bool _loadingBranches = true;
  bool _checkingQuotedRedirect = false;
  bool _didRedirectToPendingQuote = false;

  bool _configLoading = false;
  String? _configError;
  Map<String, dynamic> _eventConfig = {};
  final Map<String, int> _addonQtyById = {};
  final Map<String, Set<String>> _addonColorsById = {};

  // Default balloon color palette used when the addon does not provide its own.
  static const List<Map<String, dynamic>> _defaultBalloonColors = [
    {'name': 'أحمر', 'hex': 0xFFEF4444},
    {'name': 'وردي', 'hex': 0xFFEC4899},
    {'name': 'أزرق', 'hex': 0xFF3B82F6},
    {'name': 'سماوي', 'hex': 0xFF06B6D4},
    {'name': 'أخضر', 'hex': 0xFF10B981},
    {'name': 'أصفر', 'hex': 0xFFEAB308},
    {'name': 'ذهبي', 'hex': 0xFFD4AF37},
    {'name': 'بنفسجي', 'hex': 0xFF8B5CF6},
    {'name': 'أبيض', 'hex': 0xFFF8FAFC},
    {'name': 'أسود', 'hex': 0xFF1E293B},
  ];

  bool _termsAccepted = false;
  String _paymentOption = 'full';
  int _persons = 7;

  static const int _fixedDurationHours = 2;

  final List<String> _eventTypes = [
    'birthday',
    'graduation',
    'family',
    'other',
  ];

  // Local state
  String? _selectedType;
  String? _selectedPackageId;
  String? _selectedBranchId;
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  String? _couponCode;
  num _couponDiscount = 0;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<EventRequestCubit>();
    _loadBranches();
    if (widget.branchId != null) {
      _selectedBranchId = widget.branchId;
      _reloadEventConfig();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bid = _selectedBranchId;
      // A guest has no requests yet (and the list needs a token).
      if (bid != null &&
          bid.isNotEmpty &&
          context.read<AuthCubit>().state is Authenticated) {
        _tryRedirectQuotedPaymentIfAny(bid);
      }
    });
  }

  Future<void> _tryRedirectQuotedPaymentIfAny(String branchId) async {
    if (!mounted || branchId.isEmpty || _didRedirectToPendingQuote) return;
    setState(() => _checkingQuotedRedirect = true);
    try {
      final id = await _cubit.findQuotedRequestIdForBranch(branchId);
      if (!mounted || _didRedirectToPendingQuote) return;
      if (id != null && id.isNotEmpty) {
        _didRedirectToPendingQuote = true;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => EventRequestDetailsPage(requestId: id),
          ),
        );
        return;
      }
    } finally {
      if (mounted && !_didRedirectToPendingQuote) {
        setState(() => _checkingQuotedRedirect = false);
      }
    }
  }

  String _getEventTypeTranslation(String type) {
    switch (type) {
      case 'birthday':
        return 'event_type_birthday'.tr();
      case 'graduation':
        return 'event_type_graduation'.tr();
      case 'family':
        return 'event_type_family'.tr();
      case 'corporate':
        return 'event_type_corporate'.tr();
      case 'wedding':
        return 'event_type_wedding'.tr();
      case 'other':
        return 'event_type_other'.tr();
      default:
        return type;
    }
  }

  Color _getEventTypeColor(String type) {
    switch (type) {
      case 'birthday':
        return const Color(0xFFEC4899);
      case 'graduation':
        return const Color(0xFF8B5CF6);
      case 'family':
        return const Color(0xFF06B6D4);
      case 'corporate':
        return const Color(0xFF3B82F6);
      case 'wedding':
        return const Color(0xFFF43F5E);
      default:
        return AppColors.primaryOrange;
    }
  }

  IconData _getEventTypeIcon(String type) {
    switch (type) {
      case 'birthday':
        return Iconsax.cake;
      case 'graduation':
        return Iconsax.medal_star;
      case 'family':
        return Iconsax.home_2;
      case 'corporate':
        return Iconsax.briefcase;
      case 'wedding':
        return Iconsax.heart;
      default:
        return Iconsax.star;
    }
  }

  List<EventPackage> get _packages =>
      EventPackage.listFrom(_eventConfig, _selectedType);

  /// Null when the branch has no packages, or none is picked for this type.
  EventPackage? get _selectedPackage =>
      _packages.where((p) => p.id == _selectedPackageId).firstOrNull;

  /// Persons limit and extra-person pricing are set by the admin (API config),
  /// or by the picked package.
  int get _maxPersons {
    final package = _selectedPackage;
    if (package != null) return package.maxPersons;
    final v = _eventConfig['maxPersons'];
    return v is num && v >= 1 ? v.toInt() : 15;
  }

  int get _includedPersons {
    final package = _selectedPackage;
    if (package != null) return package.includedPersons;
    final v = _eventConfig['includedPersons'];
    return v is num ? v.toInt() : 10;
  }

  num get _extraPersonPrice {
    final package = _selectedPackage;
    if (package != null) return package.extraPersonPrice;
    final v = _eventConfig['extraPersonPrice'];
    return v is num ? v : 35;
  }

  int get _extraPersons =>
      _persons > _includedPersons ? _persons - _includedPersons : 0;

  num get _extraPersonsAmount => _extraPersons * _extraPersonPrice;

  num get _baseHallPrice {
    final package = _selectedPackage;
    if (package != null) return package.basePrice;
    final v = _eventConfig['baseHallRentalPrice'];
    if (v is num) return v;
    return 200;
  }

  num get _depositPercent {
    final v = _eventConfig['depositPercentage'];
    if (v is num) return v;
    return 20;
  }

  List<Map<String, dynamic>> get _addonCatalog {
    final raw = _eventConfig['addOns'];
    if (raw is! List) return [];
    final items = raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final scoped = filterAddOnsForScope(items, AddOnScope.privateEvent);
    return scoped.where(_addonMatchesContext).toList();
  }

  /// Drop addons that don't apply in the current context:
  /// - Burger meal is excluded from private events.
  /// - Cake items tagged with `eventTypes` only show for matching event type.
  bool _addonMatchesContext(Map<String, dynamic> addOn) {
    final name = _addonNameNormalized(addOn);
    if (name.contains('burger') ||
        name.contains('برجر') ||
        name.contains('برغر')) {
      return false;
    }
    if (_isCakeAddon(addOn)) {
      final allowed = _addonEventTypes(addOn);
      final selected = _selectedType;
      if (allowed.isNotEmpty &&
          selected != null &&
          !allowed.contains(selected)) {
        return false;
      }
    }
    return true;
  }

  String _addonNameNormalized(Map<String, dynamic> addOn) {
    final parts = <String>[
      addOn['name']?.toString() ?? '',
      addOn['nameAr']?.toString() ?? '',
      addOn['name_ar']?.toString() ?? '',
      addOn['title']?.toString() ?? '',
    ];
    return parts.join(' ').toLowerCase();
  }

  bool _isBalloonAddon(Map<String, dynamic> addOn) {
    final n = _addonNameNormalized(addOn);
    return n.contains('balloon') || n.contains('بالون') || n.contains('بلون');
  }

  bool _isPizzaAddon(Map<String, dynamic> addOn) {
    final n = _addonNameNormalized(addOn);
    return n.contains('pizza') || n.contains('بيتزا') || n.contains('بتزا');
  }

  bool _isCakeAddon(Map<String, dynamic> addOn) {
    final n = _addonNameNormalized(addOn);
    return n.contains('cake') ||
        n.contains('كيكة') ||
        n.contains('كيكه') ||
        n.contains('كعكة') ||
        n.contains('كعكه') ||
        n.contains('تورتة') ||
        n.contains('تورته');
  }

  Set<String> _addonEventTypes(Map<String, dynamic> addOn) {
    final out = <String>{};
    for (final key in const [
      'eventTypes',
      'event_types',
      'eventType',
      'event_type',
    ]) {
      final v = addOn[key];
      if (v is String && v.isNotEmpty) out.add(v.toLowerCase());
      if (v is List) {
        for (final e in v) {
          if (e is String && e.isNotEmpty) out.add(e.toLowerCase());
        }
      }
    }
    return out;
  }

  String? _addonImageUrl(Map<String, dynamic> addOn) {
    for (final key in const [
      'imageUrl',
      'image_url',
      'image',
      'photo',
      'thumbnail',
    ]) {
      final v = addOn[key];
      if (v is String && v.trim().isNotEmpty) {
        // Uploaded images come back as a relative '/uploads/...' path;
        // resolve to an absolute URL the network image loader can use.
        return resolveFileUrl(v.trim());
      }
    }
    return null;
  }

  /// Color options for a balloon addon. Supports either:
  ///   colors: ["أحمر", "أزرق"]                 → string list, default hex resolved
  ///   colors: [{name: "ذهبي", hex: "#D4AF37"}] → object list
  /// Falls back to a built-in palette.
  List<Map<String, dynamic>> _balloonColorOptions(Map<String, dynamic> addOn) {
    final raw =
        addOn['colors'] ?? addOn['colorOptions'] ?? addOn['color_options'];
    if (raw is List && raw.isNotEmpty) {
      final out = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is String && item.isNotEmpty) {
          out.add({'name': item, 'hex': _resolveColorHex(item)});
        } else if (item is Map) {
          final name = (item['name'] ?? item['label'] ?? '').toString();
          if (name.isEmpty) continue;
          final hexRaw = item['hex'] ?? item['value'] ?? item['color'];
          out.add({
            'name': name,
            'hex': _parseHex(hexRaw) ?? _resolveColorHex(name),
          });
        }
      }
      if (out.isNotEmpty) return out;
    }
    return _defaultBalloonColors;
  }

  int _resolveColorHex(String name) {
    final match = _defaultBalloonColors.firstWhere(
      (c) => (c['name'] as String) == name,
      orElse: () => const {'hex': 0xFF94A3B8},
    );
    return match['hex'] as int;
  }

  int? _parseHex(Object? raw) {
    if (raw is int) return 0xFF000000 | raw;
    if (raw is! String) return null;
    var s = raw.trim();
    if (s.startsWith('#')) s = s.substring(1);
    if (s.length == 6) s = 'FF$s';
    final v = int.tryParse(s, radix: 16);
    return v;
  }

  List<String> get _availableSlotLabels {
    final raw = _eventConfig['timeSlots'];
    if (raw is List && raw.isNotEmpty) {
      return raw.map((e) => e.toString()).toList();
    }
    return List<String>.from(_kPrivateEventTimeSlots);
  }

  List<String> get _bookedSlotLabels {
    final raw = _eventConfig['bookedTimeSlots'];
    if (raw is! List) return [];
    return raw.map((e) => e.toString()).toList();
  }

  /// All slots to display (available + booked), ordered by the canonical list
  /// so booked slots stay visible and explicitly marked instead of hidden.
  List<String> get _allSlotLabels {
    final all = <String>{..._availableSlotLabels, ..._bookedSlotLabels};
    final ordered = _kPrivateEventTimeSlots.where(all.contains).toList();
    for (final slot in all) {
      if (!ordered.contains(slot)) ordered.add(slot);
    }
    return ordered;
  }

  List<String> get _termsList {
    final raw = _eventConfig['terms'];
    if (raw is! List) return [];
    return raw.map((e) => e.toString()).toList();
  }

  num _addonsSubtotal() {
    num sum = 0;
    for (final e in _addonCatalog) {
      final id = e['id']?.toString() ?? '';
      final qty = _addonQtyById[id] ?? 0;
      if (qty <= 0) continue;
      final price = e['price'] is num ? e['price'] : 0;
      sum += price * qty;
    }
    return sum;
  }

  num get _grossTotal =>
      _baseHallPrice + _extraPersonsAmount + _addonsSubtotal();

  num get _totalAmount {
    final net = _grossTotal - _couponDiscount;
    return net < 0 ? 0 : net;
  }

  double get _depositAmount =>
      (_totalAmount * _depositPercent / 100).toDouble();

  bool _slotSelectable(String slot) {
    if (_bookedSlotLabels.contains(slot)) return false;
    return _availableSlotLabels.contains(slot);
  }

  Future<void> _loadBranches() async {
    setState(() => _loadingBranches = true);
    try {
      final repo = BranchesRepositoryImpl(api: BranchesApi());
      final branchEntities = await repo.getAllBranches(includeInactive: false);
      if (!mounted) return;
      setState(() {
        _branches = branchEntities
            .map((e) => BranchModel.fromEntity(e))
            .where((branch) => branch.hasEventBookings)
            .toList();
        _loadingBranches = false;
        if (widget.branchId != null &&
            !_branches.any((branch) => branch.id == widget.branchId)) {
          _selectedBranchId = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingBranches = false);
    }
  }

  Future<void> _reloadEventConfig() async {
    final branchId = _selectedBranchId;
    if (branchId == null || branchId.isEmpty) return;
    final date = _selectedDate;

    setState(() {
      _configLoading = true;
      _configError = null;
    });

    try {
      final dateStr = _selectedDate != null
          ? '${_selectedDate!.year.toString().padLeft(4, '0')}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
          : null;

      final map = await _cubit.loadEventConfig(
        branchId: branchId,
        date: dateStr,
      );

      // A newer request, for the date picked meanwhile, owns the result.
      if (!mounted || date != _selectedDate) return;
      setState(() {
        _eventConfig = map;
        _configLoading = false;
        if (_selectedTimeSlot != null && !_slotSelectable(_selectedTimeSlot!)) {
          _selectedTimeSlot = null;
        }
        if (_persons > _maxPersons) {
          _persons = _maxPersons;
        }
      });
    } catch (e) {
      if (!mounted || date != _selectedDate) return;
      setState(() {
        _configError = e.toString();
        _configLoading = false;
      });
    }
  }

  List<Map<String, dynamic>>? _buildAddOnsPayload() {
    final out = <Map<String, dynamic>>[];
    for (final item in _addonCatalog) {
      final id = item['id']?.toString() ?? '';
      final qty = _addonQtyById[id] ?? 0;
      if (qty <= 0) continue;
      final entry = <String, dynamic>{
        'id': id,
        'name': item['name']?.toString() ?? '',
        'price': item['price'] is num ? item['price'] : 0,
        'quantity': qty,
      };
      if (_isBalloonAddon(item)) {
        final colors = _addonColorsById[id];
        if (colors != null && colors.isNotEmpty) {
          entry['colors'] = colors.toList();
        }
      }
      out.add(entry);
    }
    return out.isEmpty ? null : out;
  }

  bool _canProceedFromStep(int step) {
    switch (step) {
      case 0:
        return _isAllDataComplete;
      case 1:
        return true;
      default:
        return false;
    }
  }

  bool get _isAllDataComplete {
    return _selectedType != null &&
        _selectedBranchId != null &&
        _selectedDate != null &&
        _selectedTimeSlot != null &&
        (_packages.isEmpty || _selectedPackage != null) &&
        _termsAccepted;
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1 && _canProceedFromStep(_currentStep)) {
      final fromStep = _currentStep;
      setState(() => _currentStep++);

      if (fromStep == 0 && _currentStep == 1) {
        if (_selectedBranchId != null &&
            _availableSlotLabels.isEmpty &&
            !_configLoading) {
          _reloadEventConfig();
        }
      }
    } else {
      setState(() {});
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  String _getStepTitle(int step) {
    switch (step) {
      case 0:
        return 'private_event_booking_details'.tr();
      case 1:
        return 'private_event_booking_summary'.tr();
      default:
        return '';
    }
  }

  /// Ember header with the back button, page title and the step tracker.
  Widget _buildProgressIndicator() {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, top + 8, 16, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _ember,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  // Material arrows mirror themselves in RTL.
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'create_special_booking_request'.tr(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('🎉', style: const TextStyle(fontSize: 14))
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .rotate(begin: -0.06, end: 0.06, duration: 700.ms),
                  ],
                ),
              ),
              const SizedBox(width: 42),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (var index = 0; index < _totalSteps; index++) ...[
                if (index > 0)
                  Expanded(
                    child: Container(
                      height: 6,
                      margin: const EdgeInsets.only(bottom: 22),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      alignment: AlignmentDirectional.centerStart,
                      child: AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        widthFactor: index <= _currentStep ? 1 : 0,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                _buildStepNode(index),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepNode(int index) {
    final isActive = index == _currentStep;
    final isCompleted = index < _currentStep;
    final lit = isActive || isCompleted;
    return SizedBox(
      width: 96,
      child: Column(
        children: [
          AnimatedScale(
            scale: isActive ? 1.12 : 1,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: lit ? Colors.white : Colors.white.withValues(alpha: 0.2),
                border: Border.all(
                  color: isActive ? _sun : Colors.white.withValues(alpha: 0.4),
                  width: isActive ? 3 : 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: isCompleted
                    ? Icon(
                        Icons.check_rounded,
                        key: const ValueKey('done'),
                        color: _ember.last,
                        size: 20,
                      )
                    : Text(
                        '${index + 1}',
                        key: ValueKey('n$index'),
                        style: TextStyle(
                          color: lit ? _ember.last : Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _getStepTitle(index),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11.5,
              fontWeight: isActive ? FontWeight.w900 : FontWeight.w600,
              color: Colors.white.withValues(alpha: lit ? 1 : 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStep0EventTypeBranch(),
            const SizedBox(height: 16),
            _buildStep1ScheduleDetails(),
            const SizedBox(height: 16),
            _buildStep2PaymentAddons(),
          ],
        );
      case 1:
        return _buildStep3Summary();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocListener<EventRequestCubit, EventRequestState>(
        listener: (context, state) {
          if (state is EventRequestPaymentReady) {
            // Pay-First: redirect to Moyasar to complete payment or confirm wallet
            HapticFeedback.mediumImpact();
            final paymentAmount = state.amount;
            final paymentId = state.paymentId;
            final eventPayload = state.eventPayload;
            final method = state.paymentMethod;

            if (method == 'wallet') {
              _confirmWalletPayment(context, paymentId);
              return;
            }

            try {
              payments_di.initPayments();
            } catch (_) {}
            Navigator.of(context)
                .push<Object?>(
                  MaterialPageRoute<Object?>(
                    builder: (_) => _EventMoyasarPaymentPage(
                      paymentId: paymentId,
                      amount: paymentAmount,
                      eventPayload: eventPayload,
                    ),
                  ),
                )
                .then((value) {
                  if (!context.mounted) return;
                  final ok = value == true || value is String;
                  if (!ok) return;
                  final String? eventRequestId = value is String ? value : null;
                  _showSuccessAndPop(
                    context,
                    paymentId,
                    eventRequestId: eventRequestId,
                  );
                });
          } else if (state is EventRequestCreated) {
            HapticFeedback.heavyImpact();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(Iconsax.tick_circle, color: Colors.white, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Text('request_created_successfully'.tr())),
                  ],
                ),
                backgroundColor: AppColors.successColor,
              ),
            );
            if (_paymentOption == 'deposit') {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => EventRequestDetailsPage(
                    requestId: state.request.id,
                    initialPayableAmount: _depositAmount,
                    initialGrandTotal: _totalAmount.toDouble(),
                    initialAddonsTotal: _addonsSubtotal().toDouble(),
                    initialPaymentOption: _paymentOption,
                    initialSelectedTimeSlot: _selectedTimeSlot,
                    autoStartPayment: true,
                  ),
                ),
              );
              return;
            }
            Navigator.pop(context);
          } else if (state is EventRequestCreateError) {
            final redirectId = state.redirectToRequestId;
            if (redirectId != null && redirectId.isNotEmpty) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      EventRequestDetailsPage(requestId: redirectId),
                ),
              );
              return;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(Iconsax.warning_2, color: Colors.white, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Text(state.message)),
                  ],
                ),
                backgroundColor: AppColors.errorColor,
              ),
            );
          }
        },
        child: Stack(
          children: [
            Scaffold(
              backgroundColor: _cream,
              body: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildProgressIndicator(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        switchInCurve: Curves.easeOutCubic,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.04),
                              end: Offset.zero,
                            ).animate(a),
                            child: child,
                          ),
                        ),
                        child: SingleChildScrollView(
                          key: ValueKey(_currentStep),
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                          child: _buildStepContent(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: _buildBottomBar(),
            ),
            if (_checkingQuotedRedirect)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.25),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: _ember.last,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final canProceed = _canProceedFromStep(_currentStep);
    final isLastStep = _currentStep == _totalSteps - 1;
    final canSubmit = isLastStep ? _isAllDataComplete : canProceed;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (_currentStep > 0)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _previousStep();
                },
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _peach, width: 2),
                  ),
                  // Material arrows mirror themselves in RTL.
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    size: 22,
                    color: _brown,
                  ),
                ),
              ),
            if (_currentStep > 0) const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: canSubmit
                    ? () {
                        HapticFeedback.mediumImpact();
                        if (isLastStep) {
                          _submit();
                        } else {
                          _nextStep();
                        }
                      }
                    : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: canSubmit
                        ? const LinearGradient(colors: _ember)
                        : null,
                    color: canSubmit ? null : const Color(0xFFF3E8DC),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: canSubmit
                        ? [
                            BoxShadow(
                              color: _ember.last.withValues(alpha: 0.35),
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          isLastStep
                              ? 'pay_and_send_request'.tr()
                              : 'continue_step'.tr(),
                          style: TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: canSubmit
                                ? Colors.white
                                : const Color(0xFFBFA68C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: canSubmit
                              ? Colors.white.withValues(alpha: 0.25)
                              : Colors.transparent,
                        ),
                        child: Icon(
                          isLastStep
                              ? Iconsax.wallet_3
                              : Icons.arrow_forward_rounded,
                          size: 18,
                          color: canSubmit
                              ? Colors.white
                              : const Color(0xFFBFA68C),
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

  // Step 0: Event Type & Branch
  Widget _buildStep0EventTypeBranch() {
    return Column(
      children: [
        _buildSectionCard(
          icon: Iconsax.star,
          iconColor: const Color(0xFFEC4899),
          title: 'event_type'.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'please_select_event_type'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  color: _brown,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final tileWidth = (constraints.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < _eventTypes.length; i++)
                        SizedBox(
                          width: tileWidth,
                          child: _buildEventTypeTile(_eventTypes[i])
                              .animate()
                              .fadeIn(delay: (70 * i).ms, duration: 300.ms)
                              .scaleXY(
                                begin: 0.8,
                                end: 1,
                                delay: (70 * i).ms,
                                duration: 500.ms,
                                curve: Curves.easeOutBack,
                              ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          icon: Iconsax.building_3,
          iconColor: AppColors.primaryRed,
          title: 'branch'.tr(),
          child: _loadingBranches
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              // The branch comes from the branch details page and can't be
              // changed here.
              : _buildLockedBranch(),
        ),
      ],
    );
  }

  Widget _buildLockedBranch() {
    final name = _branches
        .where((b) => b.id == _selectedBranchId)
        .map((b) => b.nameAr)
        .firstOrNull;
    if (name == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primaryRed.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.primaryRed.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(Iconsax.warning_2, color: AppColors.primaryRed, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'branch_not_available_for_request'.tr(),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryRed,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(Iconsax.location5, color: _ember.first, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
          const Icon(Iconsax.lock_1, color: _brown, size: 18),
        ],
      ),
    );
  }

  // Step 1: Schedule & Details
  Widget _buildStep1ScheduleDetails() {
    return Column(
      children: [
        _buildSectionCard(
          icon: Iconsax.calendar_1,
          iconColor: const Color(0xFF8B5CF6),
          title: 'preferred_date'.tr(),
          child: GestureDetector(
            onTap: () async {
              HapticFeedback.selectionClick();
              final now = DateTime.now();
              final tomorrow = DateTime(
                now.year,
                now.month,
                now.day,
              ).add(const Duration(days: 1));
              final picked = await showDatePicker(
                context: context,
                firstDate: tomorrow,
                lastDate: now.add(const Duration(days: 365)),
                initialDate: _selectedDate ?? tomorrow,
                builder: (context, child) => Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: Theme.of(context).colorScheme.copyWith(
                      primary: _ember.last,
                      onPrimary: Colors.white,
                      surface: Colors.white,
                    ),
                    datePickerTheme: DatePickerThemeData(
                      backgroundColor: Colors.white,
                      headerBackgroundColor: _ember.first,
                      headerForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                  ),
                  child: child!,
                ),
              );
              if (!mounted || picked == null) return;
              setState(() {
                _selectedDate = picked;
                _selectedTimeSlot = null;
              });
              _reloadEventConfig();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(12),
              decoration: _fieldDecoration(active: _selectedDate != null),
              child: Row(
                children: [
                  _selectedDate != null
                      ? _buildCalendarBadge(_selectedDate!)
                      : Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Iconsax.calendar_add,
                            size: 22,
                            color: Color(0xFF8B5CF6),
                          ),
                        ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _selectedDate != null
                          ? DateFormat.yMMMMd('en').format(_selectedDate!)
                          : 'select_date'.tr(),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _selectedDate != null
                            ? _ink
                            : const Color(0xFFBFA68C),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 24,
                    color: _selectedDate != null ? _ember.first : _brown,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_selectedDate != null) ...[
          const SizedBox(height: 16),
          _buildSectionCard(
            icon: Iconsax.clock,
            iconColor: const Color(0xFF06B6D4),
            title: 'select_slot'.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_configLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (_configError != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Iconsax.warning_2,
                          color: Colors.red.shade700,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _configError!,
                            style: TextStyle(
                              color: Colors.red.shade700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_allSlotLabels.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cream,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Iconsax.info_circle,
                          color: Color(0xFFB89C80),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'no_slots_available_for_date'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            color: Color(0xFFB89C80),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _allSlotLabels.map((slot) {
                      final isBooked = _bookedSlotLabels.contains(slot);
                      final selected = _selectedTimeSlot == slot;

                      return GestureDetector(
                        onTap: () {
                          if (isBooked) {
                            HapticFeedback.heavyImpact();
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Row(
                                    children: [
                                      const Icon(
                                        Iconsax.warning_2,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'slot_already_booked_message'.tr(),
                                        ),
                                      ),
                                    ],
                                  ),
                                  backgroundColor: AppColors.errorColor,
                                ),
                              );
                            return;
                          }
                          HapticFeedback.selectionClick();
                          setState(() => _selectedTimeSlot = slot);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected && !isBooked
                                ? const LinearGradient(colors: _ember)
                                : null,
                            color: isBooked
                                ? const Color(0xFFF3EDE6)
                                : selected
                                ? null
                                : _cream,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected && !isBooked
                                  ? Colors.white
                                  : _peach,
                              width: 2,
                            ),
                            boxShadow: selected && !isBooked
                                ? [
                                    BoxShadow(
                                      color: _ember.last.withValues(
                                        alpha: 0.35,
                                      ),
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isBooked ? Iconsax.lock_1 : Iconsax.clock,
                                size: 16,
                                color: isBooked
                                    ? const Color(0xFFCBB59E)
                                    : selected
                                    ? Colors.white
                                    : _ember.first,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatEventTimeSlotRange12h(slot, 'en'),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  decoration: isBooked
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                  color: isBooked
                                      ? const Color(0xFFCBB59E)
                                      : selected
                                      ? Colors.white
                                      : _ink,
                                ),
                              ),
                              if (isBooked) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.errorColor.withOpacity(
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'slot_already_booked'.tr(),
                                    style: TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.errorColor,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                if (_selectedTimeSlot != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _cream,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Iconsax.timer, size: 16, color: _brown),
                        const SizedBox(width: 8),
                        Text(
                          '${'duration_hours'.tr()}: $_fixedDurationHours',
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: _brown,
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
        const SizedBox(height: 16),
        if (_packages.isNotEmpty) ...[
          _buildSectionCard(
            icon: Iconsax.gift,
            iconColor: const Color(0xFFEC4899),
            title: 'event_package_choose'.tr(),
            child: Column(
              children: [
                for (final package in _packages)
                  EventPackageTile(
                    package: package,
                    selected: package.id == _selectedPackageId,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedPackageId = package.id;
                        _persons = package.includedPersons;
                      });
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        _buildSectionCard(
          icon: Iconsax.people,
          iconColor: const Color(0xFF3B82F6),
          title: 'persons_count'.tr(),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: _fieldDecoration(),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Iconsax.people5,
                    size: 22,
                    color: Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'event_max_persons_hint'.tr(
                          args: [_maxPersons.toString()],
                        ),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 12,
                          color: Color(0xFFB89C80),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: a,
                          child: FadeTransition(opacity: a, child: child),
                        ),
                        child: Text(
                          '$_persons',
                          key: ValueKey(_persons),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildCounterButton(
                  icon: Iconsax.minus,
                  onTap: _persons > 1
                      ? () {
                          HapticFeedback.selectionClick();
                          setState(() => _persons--);
                        }
                      : null,
                  color: const Color(0xFF3B82F6),
                ),
                const SizedBox(width: 8),
                _buildCounterButton(
                  icon: Iconsax.add,
                  onTap: _persons < _maxPersons
                      ? () {
                          HapticFeedback.selectionClick();
                          setState(() => _persons++);
                        }
                      : null,
                  color: const Color(0xFF3B82F6),
                ),
              ],
            ),
          ),
        ),
        if (_extraPersonPrice > 0 && _maxPersons > _includedPersons) ...[
          const SizedBox(height: 8),
          Text(
            'event_extra_person_note'.tr(
              args: [
                _includedPersons.toString(),
                _extraPersonPrice % 1 == 0
                    ? _extraPersonPrice.toInt().toString()
                    : _extraPersonPrice.toStringAsFixed(2),
              ],
            ),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              color: Color(0xFFB89C80),
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  // Step 2: Payment & Add-ons
  Widget _buildStep2PaymentAddons() {
    return Column(
      children: [
        _buildSectionCard(
          icon: Iconsax.wallet_3,
          iconColor: AppColors.luxuryGold,
          title: 'select_payment_method'.tr(),
          child: Column(
            children: [
              _buildPaymentOption(
                value: 'full',
                title: 'trip_pay_full'.tr(),
                subtitle: 'pay_total_now'.tr(),
                icon: Iconsax.wallet_3,
                color: AppColors.successColor,
              ),
              _buildPaymentOption(
                value: 'deposit',
                title: 'pay_deposit'.tr(args: [_depositPercent.toString()]),
                subtitle: 'pay_percentage_now'.tr(),
                icon: Iconsax.bank,
                color: AppColors.luxuryGold,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_addonCatalog.isNotEmpty)
          _buildSectionCard(
            icon: Iconsax.box,
            iconColor: const Color(0xFFEC4899),
            title: 'trip_addons'.tr(),
            child: Column(
              children: [
                ..._addonCatalog.map(_buildAddonRow),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'trip_addons_total'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _brown,
                        ),
                      ),
                      Text(
                        '${_addonsSubtotal() % 1 == 0 ? _addonsSubtotal().toInt() : _addonsSubtotal().toStringAsFixed(2)} ${'currency'.tr()}',
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryOrange,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (_addonCatalog.isNotEmpty) const SizedBox(height: 16),
        _buildSectionCard(
          icon: Iconsax.note_2,
          iconColor: const Color(0xFFF59E0B),
          title: 'additional_notes'.tr(),
          child: TextFormField(
            initialValue: _notes,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
            decoration: _inputDecoration('special_requirements_hint'.tr()),
            maxLines: null,
            minLines: 3,
            onChanged: (value) => _notes = value,
          ),
        ),
        const SizedBox(height: 16),
        if (_termsList.isNotEmpty)
          _buildSectionCard(
            icon: Iconsax.document,
            iconColor: AppColors.greyMedium,
            title: 'terms_and_conditions'.tr(),
            child: Column(
              children: [
                ..._termsList.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.successColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Iconsax.tick_circle,
                            size: 12,
                            color: AppColors.successColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            t,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _brown,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _termsAccepted = !_termsAccepted);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _termsAccepted
                          ? AppColors.successColor.withOpacity(0.08)
                          : _cream,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _termsAccepted
                            ? AppColors.successColor.withOpacity(0.3)
                            : _peach,
                      ),
                    ),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _termsAccepted
                                ? AppColors.successColor
                                : Colors.transparent,
                            border: Border.all(
                              color: _termsAccepted
                                  ? AppColors.successColor
                                  : Color(0xFFE0CDB8),
                              width: 2,
                            ),
                          ),
                          child: _termsAccepted
                              ? const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'accept_terms_conditions'.tr(),
                            style: TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _termsAccepted
                                  ? AppColors.successColor
                                  : _brown,
                            ),
                          ),
                        ),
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

  // Step 3: Summary
  Widget _buildStep3Summary() {
    final addons = _addonsSubtotal();
    final total = _totalAmount;
    final dep = _depositAmount;
    final rem = total - dep;

    return Column(
      children: [
        _buildSectionCard(
          icon: Iconsax.star,
          iconColor: _selectedType != null
              ? _getEventTypeColor(_selectedType!)
              : AppColors.primaryOrange,
          title: 'event_info'.tr(),
          child: Column(
            children: [
              _buildSummaryRow(
                'event_type'.tr(),
                _selectedType != null
                    ? _getEventTypeTranslation(_selectedType!)
                    : '-',
                Iconsax.cake,
              ),
              _buildSummaryRow(
                'branch'.tr(),
                _branches
                        .where((b) => b.id == _selectedBranchId)
                        .map((b) => b.nameAr)
                        .firstOrNull ??
                    '-',
                Iconsax.building_3,
              ),
              _buildSummaryDateTimeRow(
                'date_time'.tr(),
                _selectedDate != null && _selectedTimeSlot != null
                    // LTR isolate keeps the Latin date and time range in
                    // order inside the RTL layout.
                    ? '$_ltrStart${DateFormat('yyyy/MM/dd').format(_selectedDate!)} · ${formatEventTimeSlotRange12h(_selectedTimeSlot!, 'en')}$_ltrEnd'
                    : '-',
                Iconsax.calendar_1,
              ),
              _buildSummaryRow(
                'duration'.tr(),
                '$_fixedDurationHours ${'hours'.tr()}',
                Iconsax.timer,
              ),
              _buildSummaryRow(
                'persons_count'.tr(),
                '$_persons ${'persons'.tr()}',
                Iconsax.people,
              ),
              if (_selectedPackage?.items.isNotEmpty ?? false)
                _buildSummaryRow(
                  'event_package_services'.tr(),
                  _selectedPackage!.items.join('، '),
                  Iconsax.gift,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          icon: Iconsax.receipt,
          iconColor: AppColors.primaryOrange,
          title: 'price_summary'.tr(),
          headerColor: AppColors.primaryRed,
          child: Column(
            children: [
              _buildPriceRow(
                _selectedPackage?.name ?? 'hall_rental'.tr(),
                _baseHallPrice,
              ),
              if (_extraPersons > 0)
                _buildPriceRow(
                  'event_extra_persons'.tr(args: [_extraPersons.toString()]),
                  _extraPersonsAmount,
                ),
              if (addons > 0) _buildPriceRow('trip_addons'.tr(), addons),
              const SizedBox(height: 12),
              CouponField(
                amount: _grossTotal.toDouble(),
                branchId: _selectedBranchId,
                productType: 'event',
                onChanged: (result) {
                  setState(() {
                    _couponCode = result?.code;
                    _couponDiscount = result?.discount ?? 0;
                  });
                },
              ),
              const SizedBox(height: 12),
              RewardChoiceCard(
                branchId: _selectedBranchId,
                productType: 'event',
                quantity: 1,
                amount: (_grossTotal - _couponDiscount).toDouble(),
              ),
              if (_couponDiscount > 0) ...[
                const SizedBox(height: 8),
                _buildPriceRow(
                  'coupon_discount'.tr(),
                  _couponDiscount,
                  valueColor: AppColors.successColor,
                ),
              ],
              const SizedBox(height: 12),
              Divider(
                height: 1,
                color: AppColors.primaryOrange.withOpacity(0.1),
              ),
              const SizedBox(height: 12),
              _buildPriceRow('total'.tr(), total, isBold: true, isTotal: true),
              if (_paymentOption == 'deposit') ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.luxuryGold.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      _buildPriceRow(
                        'deposit_now'.tr(),
                        dep,
                        valueColor: AppColors.luxuryGold,
                      ),
                      const SizedBox(height: 6),
                      _buildPriceRow(
                        'remaining_later'.tr(),
                        rem,
                        valueColor: _brown,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_addonQtyById.isNotEmpty && _addonQtyById.values.any((v) => v > 0))
          _buildSectionCard(
            icon: Iconsax.box,
            iconColor: const Color(0xFFEC4899),
            title: 'selected_addons'.tr(),
            child: Column(
              children: _addonCatalog
                  .where(
                    (item) =>
                        (_addonQtyById[item['id']?.toString() ?? ''] ?? 0) > 0,
                  )
                  .map((item) {
                    final id = item['id']?.toString() ?? '';
                    final colors = _addonColorsById[id];
                    final hasColors = colors != null && colors.isNotEmpty;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFEC4899,
                                  ).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Iconsax.add,
                                  size: 14,
                                  color: const Color(0xFFEC4899),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item['name']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontFamily: 'MontserratArabic',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                ),
                              ),
                              Text(
                                'x${_addonQtyById[id]}',
                                style: TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryOrange,
                                ),
                              ),
                            ],
                          ),
                          if (hasColors)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 4,
                                right: 32,
                                left: 32,
                              ),
                              child: Text(
                                '${'addon_balloon_pick_colors'.tr()}: ${colors.join('، ')}',
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _brown,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  })
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildEventTypeTile(String type) {
    final isSelected = _selectedType == type;
    final color = _getEventTypeColor(type);
    final deep = Color.lerp(color, Colors.black, 0.18)!;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _selectedType = type;
          if (_persons > _maxPersons) _persons = _maxPersons;
        });
      },
      child: AnimatedScale(
        scale: isSelected ? 1.03 : 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          height: 96,
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, deep],
                  )
                : null,
            color: isSelected ? null : color.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelected ? Colors.white : color.withValues(alpha: 0.25),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isSelected ? 0.4 : 0.12),
                offset: Offset(0, isSelected ? 6 : 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.25)
                            : Colors.white,
                      ),
                      child: Icon(
                        _getEventTypeIcon(type),
                        size: 22,
                        color: isSelected ? Colors.white : color,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _getEventTypeTranslation(type),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: isSelected ? Colors.white : _ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child:
                      Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.check_rounded, size: 15, color: deep),
                      ).animate().scaleXY(
                        begin: 0,
                        end: 1,
                        curve: Curves.elasticOut,
                        duration: 600.ms,
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tear-off calendar page showing the picked day.
  Widget _buildCalendarBadge(DateTime date) {
    return Container(
          width: 50,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.2),
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 18,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: _ember),
                ),
                child: Text(
                  DateFormat.MMM('en').format(date).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${date.day}',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        )
        .animate(key: ValueKey(date))
        .scaleXY(
          begin: 0.5,
          end: 1,
          curve: Curves.elasticOut,
          duration: 700.ms,
        );
  }

  /// Field-like container used inside section cards (date, persons…).
  BoxDecoration _fieldDecoration({bool active = false}) => BoxDecoration(
    color: active ? _ember.first.withValues(alpha: 0.06) : _cream,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: active ? _ember.first.withValues(alpha: 0.5) : _peach,
      width: 2,
    ),
  );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      fontFamily: 'MontserratArabic',
      color: Color(0xFFBFA68C),
      fontWeight: FontWeight.w600,
    ),
    filled: true,
    fillColor: _cream,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: _peach, width: 2),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: _peach, width: 2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: _ember.first, width: 2),
    ),
  );

  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget child,
    Color? headerColor,
  }) {
    final accent = headerColor ?? iconColor;
    return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _peach, width: 2),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.14),
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    Transform.rotate(
                      angle: -0.08,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accent,
                              Color.lerp(accent, Colors.black, 0.2)!,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(icon, size: 18, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.all(16), child: child),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 350.ms)
        .slideY(
          begin: 0.08,
          end: 0,
          duration: 450.ms,
          curve: Curves.easeOutCubic,
        );
  }

  Widget _buildPaymentOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final selected = _paymentOption == value;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _paymentOption = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.08) : _cream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : _peach, width: 2),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? color : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : color,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11,
                      color: Color(0xFFB89C80),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? color : Colors.transparent,
                border: Border.all(
                  color: selected ? color : Color(0xFFE0CDB8),
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddonRow(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? '';
    final name = item['name']?.toString() ?? id;
    final price = item['price'] is num ? item['price'] : 0;
    final qty = _addonQtyById[id] ?? 0;
    final imageUrl = _addonImageUrl(item);
    final isPizza = _isPizzaAddon(item);
    final isBalloon = _isBalloonAddon(item);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: qty > 0 ? AppColors.primaryOrange.withOpacity(0.3) : _peach,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (imageUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    imageUrl,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 56,
                      height: 56,
                      color: _peach,
                      child: const Icon(
                        Iconsax.gallery_slash,
                        size: 22,
                        color: Color(0xFFB89C80),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$price ${'currency'.tr()}',
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryOrange,
                      ),
                    ),
                    if (isPizza) ...[
                      const SizedBox(height: 4),
                      Text(
                        'addon_pizza_serves_three'.tr(),
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                children: [
                  _buildCounterButton(
                    icon: Iconsax.minus,
                    onTap: qty > 0
                        ? () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (qty - 1 <= 0) {
                                _addonQtyById.remove(id);
                                _addonColorsById.remove(id);
                              } else {
                                _addonQtyById[id] = qty - 1;
                              }
                            });
                          }
                        : null,
                    color: const Color(0xFFEC4899),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      '$qty',
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  _buildCounterButton(
                    icon: Iconsax.add,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _addonQtyById[id] = qty + 1);
                    },
                    color: const Color(0xFFEC4899),
                  ),
                ],
              ),
            ],
          ),
          if (isBalloon && qty > 0) _buildBalloonColorPicker(id, item),
        ],
      ),
    );
  }

  Widget _buildBalloonColorPicker(String id, Map<String, dynamic> item) {
    final options = _balloonColorOptions(item);
    final selected = _addonColorsById[id] ?? <String>{};
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'addon_balloon_pick_colors'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((opt) {
              final colorName = opt['name'] as String;
              final colorHex = opt['hex'] as int;
              final isSelected = selected.contains(colorName);
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    final current = _addonColorsById.putIfAbsent(
                      id,
                      () => <String>{},
                    );
                    if (isSelected) {
                      current.remove(colorName);
                      if (current.isEmpty) _addonColorsById.remove(id);
                    } else {
                      current.add(colorName);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Color(colorHex).withOpacity(0.15)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? Color(colorHex) : _peach,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Color(colorHex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Color(0xFFE0CDB8),
                            width: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        colorName,
                        style: TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? _ink : _brown,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.check, size: 12, color: _ink),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCounterButton({
    required IconData icon,
    VoidCallback? onTap,
    required Color color,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: enabled ? color : const Color(0xFFF3E8DC),
          borderRadius: BorderRadius.circular(12),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled ? Colors.white : const Color(0xFFCBB59E),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 16, color: _brown),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: _brown,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Date + time range strings are long; stacking label/value avoids RTL wrap
  /// glitches when label and value shared one [Row].
  Widget _buildSummaryDateTimeRow(String label, String value, IconData icon) {
    const labelStyle = TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: _brown,
    );
    const valueStyle = TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: _ink,
      height: 1.35,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _brown),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('$label:', style: labelStyle, textAlign: TextAlign.start),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: valueStyle,
                  textAlign: TextAlign.start,
                  softWrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRow(
    String label,
    num value, {
    bool isBold = false,
    bool isTotal = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: isTotal ? 15 : 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: _brown,
            ),
          ),
          Row(
            children: [
              Text(
                value % 1 == 0
                    ? value.toInt().toString()
                    : value.toStringAsFixed(2),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: isTotal ? 20 : 14,
                  fontWeight: FontWeight.w800,
                  color: valueColor ?? (isBold ? AppColors.primaryRed : _ink),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'currency'.tr(),
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: (valueColor ?? Color(0xFFB89C80)).withOpacity(0.7),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showSuccessAndPop(
    BuildContext context,
    String paymentId, {
    String? eventRequestId,
  }) {
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.paymentSuccess,
      arguments: {
        'paymentId': paymentId,
        if (eventRequestId != null) 'eventRequestId': eventRequestId,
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
          eventRequestId: confirm.eventRequestId,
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
    }
  }

  void _submit() {
    if (!_isAllDataComplete) return;
    LoginGate.requireLogin(context, () => _showPaymentMethodSheet(context));
  }

  void _showPaymentMethodSheet(BuildContext pageContext) {
    final total = _paymentOption == 'deposit'
        ? _depositAmount
        : _totalAmount.toDouble();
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
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 24),
            BlocProvider(
              create: (_) {
                final cubit = sl<WalletCubit>();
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
    _cubit.initiatePayFirstRequest(
      type: _selectedType!,
      branchId: _selectedBranchId!,
      selectedDate: _selectedDate!,
      selectedTimeSlot: _selectedTimeSlot!,
      durationHours: _fixedDurationHours,
      persons: _persons,
      packageId: _selectedPackage?.id,
      paymentOption: _paymentOption,
      acceptedTerms: _termsAccepted,
      paymentMethod: method,
      addOns: _buildAddOnsPayload(),
      notes: _notes?.isEmpty == true ? null : _notes,
      couponCode: _couponCode,
    );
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
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: enabled ? _peach : Color(0xFFF3E8DC)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(enabled ? 0.12 : 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 22,
                color: enabled ? iconColor : Color(0xFFE0CDB8),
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
                      fontFamily: 'MontserratArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: enabled ? _ink : Color(0xFFB89C80),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: enabled ? _brown : Color(0xFFE0CDB8),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Iconsax.arrow_right_1,
              size: 20,
              color: enabled ? Color(0xFFB89C80) : Color(0xFFE0CDB8),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline Moyasar payment page for the pay-first event request flow.
class _EventMoyasarPaymentPage extends StatelessWidget {
  final String paymentId;
  final double amount;
  final Map<String, dynamic> eventPayload;

  const _EventMoyasarPaymentPage({
    required this.paymentId,
    required this.amount,
    required this.eventPayload,
  });

  @override
  Widget build(BuildContext context) {
    final paymentConfig = buildMoyasarPaymentConfig(
      amount: amount,
      description: 'Private event booking',
      metadata: {'flow': 'event_request_pay_first', 'paymentId': paymentId},
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('pay_event_booking'.tr()),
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
            successResult: (confirm) => confirm.eventRequestId ?? true,
          ),
        ),
      ),
    );
  }
}
