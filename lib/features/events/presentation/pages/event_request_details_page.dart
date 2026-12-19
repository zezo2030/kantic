// Event Request Details Page - Presentation Layer
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/share_utils.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/event_time_slot_display.dart';
import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/di/auth_injection.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../../booking/presentation/widgets/modern_ticket_widget.dart';
import '../../../booking/data/datasources/einvoice_api.dart';
import '../../../booking/presentation/widgets/einvoice_card.dart';
import '../../../tickets/data/datasources/tickets_remote_datasource.dart';
import '../../domain/entities/event_request_entity.dart';
import '../../domain/entities/event_request_status.dart';
import '../cubit/event_request_cubit.dart';
import '../cubit/event_request_state.dart';
import '../widgets/event_invitation_sheet.dart';
import 'event_request_moyasar_payment_page.dart';
import '../../../payments/presentation/pages/samsung_pay_payment_page.dart';
import '../../../payments/presentation/services/samsung_pay_bridge.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// Left-to-right isolate around times and ids inside Arabic lines.
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);

class _EventRequestDetailsHelper {
  static String getEventTypeTranslation(String type) {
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

  /// The wax seal on the invitation flap.
  static String getEventTypeEmoji(String type) {
    switch (type) {
      case 'birthday':
        return '🎂';
      case 'graduation':
        return '🎓';
      case 'family':
        return '🏡';
      case 'corporate':
        return '💼';
      case 'wedding':
        return '💍';
      default:
        return '🎉';
    }
  }
}

/// Label, ink and emoji for the RSVP box ticked on the invitation.
({String label, Color color, String emoji}) _rsvpOf(EventRequestStatus s) {
  return switch (s) {
    EventRequestStatus.draft => (
      label: 'draft'.tr(),
      color: _brown,
      emoji: '✏️',
    ),
    EventRequestStatus.submitted => (
      label: 'submitted'.tr(),
      color: _ember.first,
      emoji: '📨',
    ),
    EventRequestStatus.underReview => (
      label: 'under_review'.tr(),
      color: _ember.first,
      emoji: '🧐',
    ),
    EventRequestStatus.quoted => (
      label: 'quoted'.tr(),
      color: _ember.first,
      emoji: '🏷️',
    ),
    EventRequestStatus.invoiced => (
      label: 'invoiced'.tr(),
      color: _ember.first,
      emoji: '🧾',
    ),
    EventRequestStatus.depositPaid => (
      label: 'status_deposit_paid'.tr(),
      color: _green,
      emoji: '🪙',
    ),
    EventRequestStatus.paid => (label: 'paid'.tr(), color: _green, emoji: '✅'),
    EventRequestStatus.confirmed => (
      label: 'confirmed'.tr(),
      color: _green,
      emoji: '🥳',
    ),
    EventRequestStatus.rejected => (
      label: 'rejected'.tr(),
      color: _ember.last,
      emoji: '😔',
    ),
  };
}

TextStyle _font(double size, FontWeight weight, Color color, {double? h}) =>
    TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: h,
    );

class EventRequestDetailsPage extends StatefulWidget {
  final String requestId;
  final double? initialPayableAmount;
  final double? initialGrandTotal;
  final double? initialAddonsTotal;
  final String? initialPaymentOption;
  final String? initialSelectedTimeSlot;
  final bool autoStartPayment;

  const EventRequestDetailsPage({
    super.key,
    required this.requestId,
    this.initialPayableAmount,
    this.initialGrandTotal,
    this.initialAddonsTotal,
    this.initialPaymentOption,
    this.initialSelectedTimeSlot,
    this.autoStartPayment = false,
  });

  @override
  State<EventRequestDetailsPage> createState() =>
      _EventRequestDetailsPageState();
}

class _EventRequestDetailsPageState extends State<EventRequestDetailsPage>
    with WidgetsBindingObserver {
  late final EventRequestCubit _eventRequestCubit;
  Timer? _paymentStatusTimer;
  List<Map<String, dynamic>> _tickets = [];
  bool _loadingTickets = false;
  String? _lastLoadedRequestId;
  bool _didAutoStartPayment = false;
  // ignore: unused_field
  bool _supportsSamsungPay = false;

  bool _isPaymentCompletedStatus(EventRequestStatus status) {
    return status == EventRequestStatus.depositPaid ||
        status == EventRequestStatus.paid ||
        status == EventRequestStatus.confirmed;
  }

  @override
  void initState() {
    super.initState();
    _eventRequestCubit = sl<EventRequestCubit>()..getRequest(widget.requestId);
    WidgetsBinding.instance.addObserver(this);
    _loadSamsungPayAvailability();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _paymentStatusTimer?.cancel();
    _eventRequestCubit.close();
    super.dispose();
  }

  Future<void> _loadSamsungPayAvailability() async {
    final supported = await SamsungPayBridge.isAvailable();
    if (!mounted) {
      return;
    }
    setState(() {
      _supportsSamsungPay = supported;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _eventRequestCubit.getRequest(widget.requestId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _eventRequestCubit,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _cream,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _TopBar(),
                Expanded(
                  child: BlocBuilder<EventRequestCubit, EventRequestState>(
                    builder: (context, state) {
                      if (state is EventRequestDetailLoading) {
                        return _buildLoadingState();
                      }

                      if (state is EventRequestDetailError) {
                        return _buildErrorState(context, state.message);
                      }

                      if (state is EventRequestDetailLoaded) {
                        if (_isPaymentCompletedStatus(state.request.status) &&
                            !_loadingTickets &&
                            _lastLoadedRequestId != state.request.id) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted &&
                                _lastLoadedRequestId != state.request.id) {
                              _loadTickets(context, state.request.id);
                            }
                          });
                        }
                        final initialPayableAmount =
                            widget.initialPayableAmount;
                        if (widget.autoStartPayment &&
                            !_didAutoStartPayment &&
                            initialPayableAmount != null &&
                            initialPayableAmount > 0 &&
                            !_isPaymentCompletedStatus(state.request.status)) {
                          _didAutoStartPayment = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            _showPaymentMethodDialog(
                              context,
                              state.request,
                              fallbackAmount: initialPayableAmount,
                            );
                          });
                        }
                        return _buildDetails(context, state.request);
                      }

                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('💌', style: TextStyle(fontSize: 54))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: -10, duration: 700.ms)
              .rotate(begin: -0.04, end: 0.04, duration: 700.ms),
          const SizedBox(height: 18),
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: _ember.last,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'loading_details'.tr(),
            style: _font(14, FontWeight.w700, _brown),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: const Text('📭', style: TextStyle(fontSize: 46)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .rotate(begin: -0.03, end: 0.03, duration: 1100.ms),
            const SizedBox(height: 22),
            Text(
              'error_loading_details'.tr(),
              textAlign: TextAlign.center,
              style: _font(18, FontWeight.w900, _ink),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: _font(13, FontWeight.w600, _brown, h: 1.5),
            ),
            const SizedBox(height: 26),
            _EmberButton(
              icon: Iconsax.refresh,
              label: 'retry'.tr(),
              compact: true,
              onTap: () {
                HapticFeedback.mediumImpact();
                context.read<EventRequestCubit>().getRequest(widget.requestId);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadTickets(BuildContext context, String eventRequestId) async {
    if (_lastLoadedRequestId == eventRequestId) return;

    setState(() {
      _loadingTickets = true;
      _lastLoadedRequestId = eventRequestId;
    });

    try {
      final cubit = context.read<EventRequestCubit>();
      final tickets = await cubit.getEventTickets(eventRequestId);
      if (mounted && _lastLoadedRequestId == eventRequestId) {
        setState(() {
          _tickets = tickets;
          _loadingTickets = false;
        });
      }
    } catch (e) {
      if (mounted && _lastLoadedRequestId == eventRequestId) {
        setState(() {
          _loadingTickets = false;
        });
      }
    }
  }

  Widget _buildDetails(BuildContext context, EventRequestEntity request) {
    final lang = context.locale.languageCode;
    final start = request.startTime.toLocal();
    final dateText =
        '${start.day} ${DateFormat('MMMM', lang).format(start)} ${start.year}'
        ' · $_lri${DateFormat('h:mm a', 'en').format(start)}$_pdi';
    final selectedTimeSlot =
        request.selectedTimeSlot ?? widget.initialSelectedTimeSlot;
    final effectivePaymentOption = _effectivePaymentOption(request);
    final addonsSubtotal = _addonsSubtotal(request);
    final hallRental = _hallRentalForUi(request, addonsSubtotal);
    final grandTotal = _grandTotalForUi(
      request,
      hallRental: hallRental,
      addonsSubtotal: addonsSubtotal,
    );
    final payableAmount = _payableAmountForUi(request);
    final depositAmount = _depositAmountForUi(request, grandTotal);
    final remainingAmount = _remainingAmountForUi(
      request,
      grandTotal,
      depositAmount,
    );
    final showDepositBreakdown =
        effectivePaymentOption == 'deposit' ||
        (depositAmount > 0 && depositAmount < grandTotal);

    var section = 0;
    Widget enter(Widget child) => child
        .animate(delay: (90 * section++).ms)
        .fadeIn(duration: 320.ms)
        .slideY(begin: 0.08, end: 0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The invitation itself: flap, seal, invitation lines, RSVP.
          enter(
            _InvitationCard(
              request: request,
              lines: [
                _InviteLine(
                  emoji: '📅',
                  label: 'date_time'.tr(),
                  value: dateText,
                ),
                if (selectedTimeSlot != null && selectedTimeSlot.isNotEmpty)
                  _InviteLine(
                    emoji: '⏰',
                    label: 'time'.tr(),
                    value:
                        '$_lri${formatEventTimeSlotRange12h(selectedTimeSlot, 'en')}$_pdi',
                  ),
                _InviteLine(
                  emoji: '⏳',
                  label: 'duration'.tr(),
                  value: 'duration_hours_value'.tr(
                    args: [request.durationHours.toString()],
                  ),
                ),
                _InviteLine(
                  emoji: '👥',
                  label: 'persons_count'.tr(),
                  value: 'persons_count_value'.tr(
                    args: [request.persons.toString()],
                  ),
                ),
                if (effectivePaymentOption != null)
                  _InviteLine(
                    emoji: '💳',
                    label: 'event_payment_option'.tr(),
                    value: _paymentOptionLabel(
                      effectivePaymentOption,
                      depositAmount,
                    ),
                  ),
                if (request.hallId != null)
                  _InviteLine(
                    emoji: '🏛️',
                    label: 'hall'.tr(),
                    value: '$_lri${request.hallId!}$_pdi',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_isPaymentCompletedStatus(request.status)) ...[
            enter(
              _EmberButton(
                icon: Iconsax.send_2,
                label: 'event_invitation_title'.tr(),
                onTap: () => showEventInvitationSheet(
                  context,
                  request: request,
                  eventLabel: _EventRequestDetailsHelper.getEventTypeTranslation(
                    request.type,
                  ),
                  onSaved: () => _eventRequestCubit.getRequest(request.id),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],

          if (request.packageItems.isNotEmpty) ...[
            enter(
              _PaperCard(
                emoji: '🎁',
                title: 'event_package_services'.tr(),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    request.packageItems.map((e) => '✓ $e').join('\n'),
                    style: _font(14, FontWeight.w700, _ink, h: 1.8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Party budget
          if (grandTotal > 0 || request.quotedPrice != null) ...[
            enter(
              _PaperCard(
                emoji: '💰',
                title: 'price_summary'.tr(),
                child: Column(
                  children: [
                    _buildPriceLine(
                      request.packageName ?? 'event_hall_rental'.tr(),
                      hallRental,
                    ),
                    if (addonsSubtotal > 0) ...[
                      const SizedBox(height: 10),
                      _buildPriceLine(
                        'event_addons_total'.tr(),
                        addonsSubtotal,
                      ),
                    ],
                    if (request.quotedPrice != null &&
                        request.quotedPrice! > 0 &&
                        (request.quotedPrice! - grandTotal).abs() > 0.01) ...[
                      const SizedBox(height: 10),
                      _buildPriceLine(
                        'quoted_price'.tr(),
                        request.quotedPrice!,
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: _DashedRule(),
                    ),
                    _buildPriceLine(
                      'event_grand_total'.tr(),
                      grandTotal,
                      isEmphasized: true,
                    ),
                    if (showDepositBreakdown) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _sun.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _sun.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildPriceLine(
                              'event_deposit_now'.tr(),
                              payableAmount > 0 ? payableAmount : depositAmount,
                              valueColor: _ember.first,
                              emoji: '🪙',
                            ),
                            const SizedBox(height: 10),
                            _buildPriceLine(
                              'event_remaining_later'.tr(),
                              remainingAmount,
                              valueColor: _brown,
                              emoji: '🕰️',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // الفاتورة الإلكترونية (زاتكا) - بعد اكتمال الدفع
          if (_isPaymentCompletedStatus(request.status))
            EInvoiceCard(recordId: request.id, source: EInvoiceSource.event),

          // P.S. note
          if (request.notes != null && request.notes!.isNotEmpty) ...[
            enter(_PsNote(text: request.notes!)),
            const SizedBox(height: 18),
          ],

          // Party favours
          if (request.addOns != null && request.addOns!.isNotEmpty) ...[
            enter(
              _PaperCard(
                emoji: '🎈',
                title: 'add_ons'.tr(),
                child: Column(
                  children: [
                    for (var i = 0; i < request.addOns!.length; i++)
                      _buildAddonRow(
                        request.addOns![i],
                        index: i,
                        last: i == request.addOns!.length - 1,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Tickets Card (if exists)
          if (_tickets.isNotEmpty) ...[
            _buildTicketsCard(context, request),
            const SizedBox(height: 16),
          ],

          // Action Buttons based on status
          enter(_buildActionButtons(context, request)),
          const SizedBox(height: 36),
        ],
      ),
    );
  }

  Widget _buildAddonRow(
    Map<String, dynamic> addon, {
    required int index,
    required bool last,
  }) {
    const favours = ['🎈', '🎁', '🍿', '🧁', '🎊'];
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _peach.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                favours[index % favours.length],
                style: const TextStyle(fontSize: 18),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                addon['name'] ?? '',
                style: _font(14, FontWeight.w800, _ink),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: _ember.first.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '×${addon['quantity'] ?? 1}',
                textDirection: TextDirection.ltr,
                style: _font(12, FontWeight.w900, _ember.first),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${_formatCurrency(_addonLineTotal(addon))} ${'currency'.tr()}',
              style: _font(13, FontWeight.w800, _brown),
            ),
          ],
        ),
        if (!last)
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 52, top: 10, bottom: 10),
            child: Divider(height: 1, color: _peach),
          ),
      ],
    );
  }

  Widget _buildPriceLine(
    String label,
    double value, {
    Color? valueColor,
    bool isEmphasized = false,
    String? emoji,
  }) {
    final amount = Text(
      '${_formatCurrency(value)} ${'currency'.tr()}',
      style: _font(
        isEmphasized ? 22 : 14,
        FontWeight.w900,
        isEmphasized ? Colors.white : (valueColor ?? _ink),
      ),
      textAlign: TextAlign.end,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (emoji != null) ...[
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: _font(
              isEmphasized ? 15 : 13,
              isEmphasized ? FontWeight.w900 : FontWeight.w700,
              isEmphasized ? _ink : _brown,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: isEmphasized
              ? ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: _ember).createShader(r),
                  child: amount,
                )
              : amount,
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context, EventRequestEntity request) {
    final payableAmount = _payableAmountForUi(request);
    final grandTotal = _grandTotalForUi(
      request,
      hallRental: _hallRentalForUi(request, _addonsSubtotal(request)),
      addonsSubtotal: _addonsSubtotal(request),
    );
    final isDepositFlow = _isDepositFlow(request);
    final remainingAmount = _remainingAmountForUi(
      request,
      grandTotal,
      _depositAmountForUi(request, grandTotal),
    );

    if (payableAmount > 0 && !_isPaymentCompletedStatus(request.status)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pay Now Button
          _EmberButton(
                icon: Iconsax.wallet_3,
                label: isDepositFlow
                    ? 'event_deposit_now'.tr()
                    : 'pay_now'.tr(),
                onTap: () {
                  HapticFeedback.heavyImpact();
                  _showPaymentMethodDialog(
                    context,
                    request,
                    fallbackAmount: payableAmount,
                  );
                },
              )
              .animate(onPlay: (c) => c.repeat())
              .shimmer(
                delay: 1600.ms,
                duration: 1200.ms,
                color: Colors.white.withValues(alpha: 0.35),
              ),
          const SizedBox(height: 12),
          // Contact Us Button
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(Iconsax.call, color: Colors.white, size: 20),
                      const SizedBox(width: 12),
                      Expanded(child: Text('contact_us_phone'.tr())),
                    ],
                  ),
                  duration: const Duration(seconds: 3),
                  backgroundColor: AppColors.primaryRed,
                ),
              );
            },
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('📞', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Text(
                    'contact_us'.tr(),
                    style: _font(15, FontWeight.w900, _ink),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (request.status == EventRequestStatus.depositPaid ||
        request.status == EventRequestStatus.paid) {
      final depositSubtitle = remainingAmount > 0
          ? '${'event_remaining_later'.tr()}: ${_formatCurrency(remainingAmount)} ${'currency'.tr()}'
          : 'payment_received_wait_confirm'.tr();
      return _buildStatusCard(
        context,
        emoji: '⏳',
        color: _ember.first,
        title: isDepositFlow
            ? 'status_deposit_paid'.tr()
            : 'waiting_confirmation'.tr(),
        subtitle: isDepositFlow
            ? depositSubtitle
            : 'payment_received_wait_confirm'.tr(),
      );
    }

    if (request.status == EventRequestStatus.confirmed) {
      return _buildStatusCard(
        context,
        emoji: '🥳',
        color: _green,
        title: 'confirmed'.tr(),
        subtitle: 'event_confirmed_success'.tr(),
      );
    }

    if (request.status == EventRequestStatus.rejected) {
      return _buildStatusCard(
        context,
        emoji: '😔',
        color: _ember.last,
        title: 'request_rejected'.tr(),
        subtitle: 'request_rejected_create_new'.tr(),
      );
    }

    if (request.status == EventRequestStatus.submitted ||
        request.status == EventRequestStatus.underReview) {
      return _buildStatusCard(
        context,
        emoji: '🧐',
        color: _ember.first,
        title: 'under_review'.tr(),
        subtitle: 'request_under_review_quote_soon'.tr(),
      );
    }

    return const SizedBox.shrink();
  }

  String _formatCurrency(double value) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  /// The host's reply, written on a small card pinned under the invitation.
  Widget _buildStatusCard(
    BuildContext context, {
    required String emoji,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 26))
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.9, 0.9),
                  end: const Offset(1.08, 1.08),
                  duration: 900.ms,
                ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _font(16, FontWeight.w900, color)),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: _font(13, FontWeight.w600, _brown, h: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketsCard(BuildContext context, EventRequestEntity request) {
    final ticketsDataSource = TicketsRemoteDataSourceImpl(
      dio: DioClient.instance,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: Row(
            children: [
              const Text('🎟️', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Text(
                'your_tickets'.tr(),
                style: _font(18, FontWeight.w900, _ink),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_tickets.length}',
                  style: _font(13, FontWeight.w900, Colors.white),
                ),
              ),
            ],
          ),
        ),
        if (_loadingTickets)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: _ember.last)),
          )
        else
          ...List.generate(_tickets.length, (index) {
            final ticket = _tickets[index];
            final ticketId = ticket['id']?.toString() ?? '';
            final status =
                ticket['status']?.toString().toLowerCase() ?? 'valid';
            final validFrom = ticket['validFrom'] != null
                ? DateTime.tryParse(ticket['validFrom'].toString())
                : null;
            final validUntil = ticket['validUntil'] != null
                ? DateTime.tryParse(ticket['validUntil'].toString())
                : null;
            final createdAt = ticket['createdAt'] != null
                ? DateTime.tryParse(ticket['createdAt'].toString())
                : null;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ModernTicketWidget(
                ticketId: ticketId,
                status: status,
                personNumber: index + 1,
                totalPersons: _tickets.length,
                validFrom: validFrom,
                validUntil: validUntil,
                createdAt: createdAt,
                onViewQr: () async {
                  try {
                    final qr = await ticketsDataSource.getTicketQr(ticketId);
                    if (!mounted) return;

                    showDialog(
                      context: context,
                      builder: (dialogContext) => Dialog(
                        backgroundColor: _cream,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: _peach,
                                          width: 1.5,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        '📱',
                                        style: TextStyle(fontSize: 20),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'qr_code'.tr(),
                                        style: _font(18, FontWeight.w900, _ink),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: _peach,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: qr.startsWith('data:image')
                                      ? Image.memory(
                                          base64Decode(qr.split(',').last),
                                        )
                                      : SelectableText(
                                          qr,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 18),
                                _EmberButton(
                                  icon: Iconsax.share,
                                  label: 'share'.tr(),
                                  onTap: () async {
                                    try {
                                      HapticFeedback.selectionClick();
                                      await shareTicketQrPreferWhatsApp(
                                        context: context,
                                        ticketId: ticketId,
                                        qrData: qr,
                                      );
                                    } catch (e) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${'error'.tr()}: ${e.toString()}',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: Text(
                                    'close'.tr(),
                                    style: _font(14, FontWeight.w800, _brown),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('qr_load_error'.tr(args: [e.toString()])),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                onCopyId: () async {
                  await Clipboard.setData(ClipboardData(text: ticketId));
                  if (!mounted) return;
                  HapticFeedback.mediumImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            Iconsax.tick_circle,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text('ticket_id_copied'.tr()),
                        ],
                      ),
                      backgroundColor: AppColors.successColor,
                    ),
                  );
                },
                onShare: () async {
                  try {
                    final qr = await ticketsDataSource.getTicketQr(ticketId);
                    if (!mounted) return;
                    await shareTicketQrPreferWhatsApp(
                      context: context,
                      ticketId: ticketId,
                      qrData: qr,
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${'error'.tr()}: ${e.toString()}'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              ),
            );
          }),
      ],
    );
  }

  void _showPaymentMethodDialog(
    BuildContext pageContext,
    EventRequestEntity request, {
    double? fallbackAmount,
  }) {
    final payableAmount = _payableAmountForUi(request, fallbackAmount);
    if (payableAmount <= 0) return;

    final authState = pageContext.read<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : null;
    final walletBalance = user?.wallet?.balance ?? 0.0;
    final hasEnoughBalance = walletBalance >= payableAmount;

    showModalBottomSheet(
      context: pageContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'select_payment_method'.tr(),
                    style: _font(20, FontWeight.w900, _ink),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _ember),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_formatCurrency(payableAmount)} ${'currency'.tr()}',
                    style: _font(13, FontWeight.w900, Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            BlocProvider(
              create: (_) {
                final cubit = GetIt.instance<WalletCubit>();
                if (cubit.state is WalletInitial) {
                  cubit.loadWallet();
                }
                return cubit;
              },
              child: BlocBuilder<WalletCubit, WalletState>(
                builder: (sheetContext, walletState) {
                  double currentBalance = walletBalance;
                  bool currentHasEnoughBalance = hasEnoughBalance;

                  if (walletState is WalletLoaded) {
                    currentBalance = walletState.wallet.balance;
                    currentHasEnoughBalance = currentBalance >= payableAmount;
                  }

                  return Column(
                    children: [
                      _buildPaymentMethodTile(
                        context: sheetContext,
                        emoji: '💳',
                        title: 'credit_card'.tr(),
                        subtitle: 'visa_mastercard'.tr(),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _processPayment(
                            pageContext,
                            request,
                            'credit_card',
                            fallbackAmount: payableAmount,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildPaymentMethodTile(
                        context: sheetContext,
                        emoji: '👛',
                        title: 'pay_with_wallet'.tr(),
                        subtitle: currentHasEnoughBalance
                            ? '${'wallet_balance'.tr()}: ${formatWalletMoney(currentBalance, 'currency'.tr())}'
                            : 'insufficient_balance'.tr(),
                        enabled: currentHasEnoughBalance,
                        onTap: currentHasEnoughBalance
                            ? () {
                                Navigator.pop(sheetContext);
                                _processPayment(
                                  pageContext,
                                  request,
                                  'wallet',
                                  fallbackAmount: payableAmount,
                                );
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

    if (GetIt.instance<WalletCubit>().state is WalletInitial) {
      GetIt.instance<WalletCubit>().loadWallet();
    }
  }

  Widget _buildPaymentMethodTile({
    required BuildContext context,
    required String emoji,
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
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _peach.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _font(15, FontWeight.w900, _ink)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: _font(
                        12,
                        FontWeight.w600,
                        enabled ? _brown : _ember.last,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                enabled ? Icons.chevron_right_rounded : Iconsax.lock_1,
                size: 22,
                color: _brown,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _processPayment(
    BuildContext context,
    EventRequestEntity request,
    String method, {
    double? fallbackAmount,
  }) {
    try {
      payments_di.initPayments();
    } catch (_) {}

    final paymentCubit = payments_di.sl<PaymentCubit>();
    final pageContext = context;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => BlocProvider.value(
        value: paymentCubit,
        child: BlocConsumer<PaymentCubit, PaymentState>(
          listener: (dialogContext, state) {
            if (state is PaymentIntentCreated) {
              if (method == 'wallet') {
                return;
              }

              final redirect = state.intent.redirectUrl;
              if (redirect != null && redirect.isNotEmpty) {
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }

                if (pageContext.mounted) {
                  HapticFeedback.mediumImpact();
                  ScaffoldMessenger.of(pageContext).showSnackBar(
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
                            child: Text('complete_payment_open_page'.tr()),
                          ),
                        ],
                      ),
                      duration: const Duration(seconds: 5),
                      backgroundColor: const Color(0xFF3B82F6),
                    ),
                  );
                }
              } else if (method == 'samsung_pay' ||
                  state.intent.isEmbeddedWalletFlow) {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!pageContext.mounted) return;
                  final payable =
                      state.intent.amount ??
                      _payableAmountForUi(request, fallbackAmount);
                  final paid = await Navigator.of(pageContext).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => SamsungPayPaymentPage(
                        eventRequestId: request.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                        walletSessionData: state.intent.walletSessionData,
                      ),
                    ),
                  );
                  if (!pageContext.mounted || paid != true) return;
                  setState(() {
                    _lastLoadedRequestId = null;
                    _tickets = [];
                  });
                  pageContext.read<EventRequestCubit>().getRequest(request.id);
                });
              } else if (method == 'credit_card') {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!pageContext.mounted) return;
                  final payable =
                      state.intent.amount ??
                      _payableAmountForUi(request, fallbackAmount);
                  final paid = await Navigator.of(pageContext).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => EventRequestMoyasarPaymentPage(
                        eventRequestId: request.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                      ),
                    ),
                  );
                  if (!pageContext.mounted) return;
                  if (paid == true) {
                    HapticFeedback.heavyImpact();
                    ScaffoldMessenger.of(pageContext).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            const Icon(
                              Iconsax.tick_circle,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text('payment_success'.tr()),
                          ],
                        ),
                        backgroundColor: AppColors.successColor,
                      ),
                    );
                    if (pageContext.mounted) {
                      setState(() {
                        _lastLoadedRequestId = null;
                        _tickets = [];
                      });
                    }
                    pageContext.read<EventRequestCubit>().getRequest(
                      request.id,
                    );
                  }
                });
              } else {
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              }
            } else if (state is PaymentSuccess) {
              _paymentStatusTimer?.cancel();
              _paymentStatusTimer = null;

              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }

              if (pageContext.mounted) {
                HapticFeedback.heavyImpact();
                ScaffoldMessenger.of(pageContext).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(
                          Iconsax.tick_circle,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text('payment_success'.tr()),
                      ],
                    ),
                    backgroundColor: AppColors.successColor,
                  ),
                );
                setState(() {
                  _lastLoadedRequestId = null;
                  _tickets = [];
                });
                pageContext.read<EventRequestCubit>().getRequest(request.id);
              }
            } else if (state is PaymentFailure) {
              _paymentStatusTimer?.cancel();
              _paymentStatusTimer = null;

              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
              if (pageContext.mounted) {
                HapticFeedback.heavyImpact();
                ScaffoldMessenger.of(pageContext).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(
                          Iconsax.warning_2,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(state.message)),
                      ],
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
          builder: (context, state) {
            return Dialog(
              backgroundColor: _cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('💳', style: TextStyle(fontSize: 44))
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: 0, end: -8, duration: 600.ms),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: _ember.last,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'processing_payment'.tr(),
                      style: _font(16, FontWeight.w900, _ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'please_wait'.tr(),
                      style: _font(13, FontWeight.w600, _brown),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    paymentCubit.payForEventRequest(eventRequest: request, method: method);
  }

  double _payableAmountForUi(
    EventRequestEntity request, [
    double? fallbackAmount,
  ]) {
    if (_isDepositFlow(request)) {
      final deposit = _depositAmountForUi(request, _grandTotalForUi(request));
      if (deposit > 0) return deposit;
    }
    if (request.amountPaid != null &&
        request.totalPrice != null &&
        request.totalPrice! > request.amountPaid!) {
      final remaining = request.totalPrice! - request.amountPaid!;
      if (remaining > 0) return remaining;
    }
    if (request.quotedPrice != null && request.quotedPrice! > 0) {
      return request.quotedPrice!;
    }
    final initial = fallbackAmount ?? widget.initialPayableAmount;
    if (initial != null && initial > 0) {
      return initial;
    }
    return 0;
  }

  String? _effectivePaymentOption(EventRequestEntity request) =>
      request.paymentOption ?? widget.initialPaymentOption;

  bool _isDepositFlow(EventRequestEntity request) =>
      _effectivePaymentOption(request) == 'deposit';

  double _addonsSubtotal(EventRequestEntity request) {
    final addOns = request.addOns;
    if (addOns == null || addOns.isEmpty) {
      return widget.initialAddonsTotal ?? 0;
    }
    return addOns.fold<double>(0, (sum, addon) => sum + _addonLineTotal(addon));
  }

  double _addonLineTotal(Map<String, dynamic> addon) {
    final price = _asDouble(addon['price']);
    final quantityRaw = addon['quantity'];
    final quantity = quantityRaw is num
        ? quantityRaw.toDouble()
        : double.tryParse(quantityRaw?.toString() ?? '') ?? 1;
    return price * quantity;
  }

  double _hallRentalForUi(EventRequestEntity request, double addonsSubtotal) {
    if (request.totalPrice != null && request.totalPrice! > addonsSubtotal) {
      return request.totalPrice! - addonsSubtotal;
    }
    if (request.quotedPrice != null && request.quotedPrice! > addonsSubtotal) {
      return request.quotedPrice! - addonsSubtotal;
    }
    final initialGrandTotal = widget.initialGrandTotal;
    if (initialGrandTotal != null && initialGrandTotal > addonsSubtotal) {
      return initialGrandTotal - addonsSubtotal;
    }
    return 200;
  }

  double _grandTotalForUi(
    EventRequestEntity request, {
    double? hallRental,
    double? addonsSubtotal,
  }) {
    if (request.totalPrice != null && request.totalPrice! > 0) {
      return request.totalPrice!;
    }
    final initialGrandTotal = widget.initialGrandTotal;
    if (initialGrandTotal != null && initialGrandTotal > 0) {
      return initialGrandTotal;
    }
    final hall =
        hallRental ?? _hallRentalForUi(request, _addonsSubtotal(request));
    final addons = addonsSubtotal ?? _addonsSubtotal(request);
    return hall + addons;
  }

  double _depositAmountForUi(EventRequestEntity request, double grandTotal) {
    if (request.depositAmount != null && request.depositAmount! > 0) {
      return request.depositAmount!;
    }
    final initialPayable = widget.initialPayableAmount;
    if (_isDepositFlow(request) &&
        initialPayable != null &&
        initialPayable > 0) {
      return initialPayable;
    }
    if (_isDepositFlow(request) && grandTotal > 0) {
      return grandTotal * 0.2;
    }
    return 0;
  }

  double _remainingAmountForUi(
    EventRequestEntity request,
    double grandTotal,
    double depositAmount,
  ) {
    if (request.remainingAmount != null && request.remainingAmount! >= 0) {
      return request.remainingAmount!;
    }
    if (request.amountPaid != null && grandTotal > request.amountPaid!) {
      return grandTotal - request.amountPaid!;
    }
    if (_isDepositFlow(request)) {
      final remaining = grandTotal - depositAmount;
      return remaining > 0 ? remaining : 0;
    }
    return 0;
  }

  String _paymentOptionLabel(String option, double depositAmount) {
    if (option == 'deposit') {
      final percent =
          widget.initialGrandTotal != null &&
              widget.initialGrandTotal! > 0 &&
              depositAmount > 0
          ? ((depositAmount / widget.initialGrandTotal!) * 100).round()
          : 20;
      return 'pay_deposit'.tr(args: [percent.toString()]);
    }
    return 'trip_pay_full'.tr();
  }

  double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'event_request_details_title'.tr(),
              style: _font(24, FontWeight.w900, _ink),
            ),
          ),
          const Text('🎉', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.06, end: 0.06, duration: 900.ms),
        ],
      ),
    );
  }
}

/// A party invitation: an ember envelope flap folded over the top with the
/// event's wax seal, confetti around it, the details written as invitation
/// lines and an RSVP box ticked with the request status.
class _InvitationCard extends StatelessWidget {
  const _InvitationCard({required this.request, required this.lines});

  final EventRequestEntity request;
  final List<_InviteLine> lines;

  static const _flap = 92.0;

  @override
  Widget build(BuildContext context) {
    final shortId = request.id.length > 8
        ? request.id.substring(0, 8)
        : request.id;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(29),
        child: Stack(
          children: [
            // Confetti scattered over the paper.
            const Positioned.fill(
              child: CustomPaint(painter: _ConfettiPainter()),
            ),
            // The flap, folded down over the top edge.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: _flap,
              child: const CustomPaint(painter: _FlapPainter()),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Wax seal at the tip of the flap.
                Padding(
                  padding: const EdgeInsets.only(top: _flap - 34),
                  child: Center(
                    child:
                        Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: _sun,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _ember.last.withValues(alpha: 0.25),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _EventRequestDetailsHelper.getEventTypeEmoji(
                                  request.type,
                                ),
                                style: const TextStyle(fontSize: 32),
                              ),
                            )
                            .animate()
                            .scale(
                              begin: const Offset(0.3, 0.3),
                              end: const Offset(1, 1),
                              duration: 650.ms,
                              curve: Curves.elasticOut,
                            )
                            .then()
                            .shake(hz: 3, rotation: 0.05, duration: 500.ms),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'event_invite_you_are_invited'.tr(),
                  textAlign: TextAlign.center,
                  style: _font(13, FontWeight.w800, _brown),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ShaderMask(
                    shaderCallback: (r) =>
                        const LinearGradient(colors: _ember).createShader(r),
                    child: Text(
                      _EventRequestDetailsHelper.getEventTypeTranslation(
                        request.type,
                      ),
                      textAlign: TextAlign.center,
                      style: _font(30, FontWeight.w900, Colors.white, h: 1.25),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _cream,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _peach),
                    ),
                    child: Text(
                      '#$shortId',
                      textDirection: TextDirection.ltr,
                      style: _font(11, FontWeight.w800, _brown),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '✦  ✦  ✦',
                  textAlign: TextAlign.center,
                  style: _font(12, FontWeight.w900, _peach),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      for (var i = 0; i < lines.length; i++)
                        lines[i]
                            .animate(delay: (250 + 70 * i).ms)
                            .fadeIn(duration: 300.ms)
                            .slideX(begin: 0.05, end: 0),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _RsvpBox(status: request.status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of the invitation: emoji, label, a dotted leader, the value.
class _InviteLine extends StatelessWidget {
  const _InviteLine({
    required this.emoji,
    required this.label,
    required this.value,
  });

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Text(label, style: _font(13, FontWeight.w700, _brown)),
            const SizedBox(width: 8),
            const Expanded(
              child: SizedBox(
                height: 4,
                child: CustomPaint(painter: _DotLeaderPainter()),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: _font(14, FontWeight.w900, _ink, h: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The reply slip at the bottom of the invitation, its box ticked with the
/// request status like a hand-filled RSVP.
class _RsvpBox extends StatelessWidget {
  const _RsvpBox({required this.status});

  final EventRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final rsvp = _rsvpOf(status);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(color: _cream.withValues(alpha: 0.7)),
      child: Column(
        children: [
          const _DashedRule(),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'event_invite_rsvp'.tr(),
                style: _font(13, FontWeight.w900, _brown),
              ),
              const Spacer(),
              Transform.rotate(
                angle: -0.05,
                child:
                    Container(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            8,
                            6,
                            14,
                            6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: rsvp.color, width: 2),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: rsvp.color,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                rsvp.label,
                                style: _font(14, FontWeight.w900, rsvp.color),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                rsvp.emoji,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ],
                          ),
                        )
                        .animate(delay: 700.ms)
                        .scale(
                          begin: const Offset(1.6, 1.6),
                          end: const Offset(1, 1),
                          duration: 380.ms,
                          curve: Curves.easeOutBack,
                        )
                        .fadeIn(duration: 200.ms),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// White paper card with an emoji heading, used for the budget and favours.
class _PaperCard extends StatelessWidget {
  const _PaperCard({
    required this.emoji,
    required this.title,
    required this.child,
  });

  final String emoji;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Text(title, style: _font(16, FontWeight.w900, _ink)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// The notes, written as a sun-yellow P.S. pinned at a slight angle.
class _PsNote extends StatelessWidget {
  const _PsNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.012,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1C9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _sun.withValues(alpha: 0.6), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'P.S.',
                  textDirection: TextDirection.ltr,
                  style: _font(16, FontWeight.w900, _ember.first),
                ),
                const SizedBox(width: 8),
                Text('notes'.tr(), style: _font(14, FontWeight.w900, _ink)),
                const Spacer(),
                const Text('📌', style: TextStyle(fontSize: 18)),
              ],
            ),
            const SizedBox(height: 10),
            Text(text, style: _font(14, FontWeight.w600, _ink, h: 1.6)),
          ],
        ),
      ),
    );
  }
}

class _EmberButton extends StatelessWidget {
  const _EmberButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: compact ? 48 : 56,
        padding: EdgeInsets.symmetric(horizontal: compact ? 26 : 0),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(compact ? 30 : 20),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.3),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(label, style: _font(16, FontWeight.w900, Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _DashedRule extends StatelessWidget {
  const _DashedRule();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 2,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter()),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _peach
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 5, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DotLeaderPainter extends CustomPainter {
  const _DotLeaderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _peach;
    for (double x = 2; x < size.width; x += 6) {
      canvas.drawCircle(Offset(x, size.height / 2), 1.3, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Envelope flap: an ember triangle hanging from the top edge with a soft
/// fold line along both sides.
class _FlapPainter extends CustomPainter {
  const _FlapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final tip = Offset(size.width / 2, size.height);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(tip.dx, tip.dy)
      ..close();

    canvas.drawShadow(path, _ember.last, 6, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _ember,
        ).createShader(Offset.zero & size),
    );

    final fold = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawLine(const Offset(18, 6), Offset(tip.dx, tip.dy - 12), fold);
    canvas.drawLine(
      Offset(size.width - 18, 6),
      Offset(tip.dx, tip.dy - 12),
      fold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fixed scatter of confetti bits, placed by fraction of the card so it
/// looks the same on every screen.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  static const _bits = <(double, double, double, int)>[
    (0.06, 0.16, 0.6, 0),
    (0.14, 0.09, -0.4, 2),
    (0.90, 0.13, 0.9, 1),
    (0.82, 0.07, -0.2, 3),
    (0.05, 0.30, 0.3, 3),
    (0.95, 0.28, -0.7, 0),
    (0.18, 0.22, 1.1, 1),
    (0.78, 0.21, 0.4, 2),
    (0.04, 0.48, -0.5, 1),
    (0.96, 0.46, 0.2, 2),
  ];

  static const _colors = [Color(0xFFFF8A00), Color(0xFFE10000), _sun, _green];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (fx, fy, angle, c) in _bits) {
      final paint = Paint()..color = _colors[c].withValues(alpha: 0.75);
      canvas.save();
      canvas.translate(fx * size.width, fy * size.height);
      canvas.rotate(angle);
      if (c.isEven) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-5, -2, 10, 4),
            const Radius.circular(2),
          ),
          paint,
        );
      } else {
        canvas.drawCircle(Offset.zero, 3, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
