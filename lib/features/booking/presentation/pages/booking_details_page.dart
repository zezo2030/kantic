// Booking Details Page - Presentation Layer
//
// Styled as an event poster: an ember headline band with a tear-off calendar
// page for the date, poster "facts" underneath and the small print below.
import '../../../../core/widgets/reward_offer.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../payments/presentation/cubit/payment_cubit.dart';
import '../../../payments/di/payments_injection.dart' as payments_di;
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../wallet/presentation/cubit/wallet_state.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../domain/entities/booking_entity.dart';
import 'package:get_it/get_it.dart';
import '../widgets/price_breakdown_card.dart';
import '../widgets/einvoice_card.dart';
import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../domain/entities/quote_entity.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../tickets/data/datasources/tickets_remote_datasource.dart';
import '../../../../core/network/dio_client.dart';
import '../../../tickets/data/models/ticket_model.dart';
import 'package:dio/dio.dart';
import '../../../activities/data/bookings_api.dart';
import '../widgets/modern_ticket_widget.dart';
import '../../../../core/utils/share_utils.dart';
import '../cubit/booking_cubit.dart';
import '../cubit/booking_state.dart';
import '../../di/booking_injection.dart';
import 'booking_moyasar_payment_page.dart';
import '../../../payments/presentation/pages/samsung_pay_payment_page.dart';
import '../../../payments/presentation/services/samsung_pay_bridge.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

/// 24h clock kept left-to-right inside Arabic text.
String _clock(DateTime d) =>
    '\u2066${DateFormat('HH:mm', 'en').format(d)}\u2069';

/// "14 أبريل 2026 · 18:30" with Western digits.
String _stamp(DateTime d, String lang) =>
    '${d.day} ${DateFormat('MMMM', lang).format(d)} ${d.year} · ${_clock(d)}';

/// Colour, emoji and label of a booking status sticker.
({Color color, String emoji, String label}) _statusMeta(String status) {
  switch (status.toLowerCase()) {
    case 'pending':
      return (
        color: const Color(0xFFB07800),
        emoji: '⏳',
        label: 'pending'.tr(),
      );
    case 'confirmed':
      return (color: _green, emoji: '✅', label: 'confirmed'.tr());
    case 'cancelled':
      return (color: _ember.last, emoji: '🚫', label: 'cancelled'.tr());
    default:
      return (color: _brown, emoji: 'ℹ️', label: status);
  }
}

class BookingDetailsPage extends StatefulWidget {
  final BookingEntity booking;
  final QuoteEntity? quote; // للعرض التفصيلي للسعر
  final Set<String>? filterTicketIds; // لتقييد العرض بمعرفات تذاكر محددة

  const BookingDetailsPage({
    super.key,
    required this.booking,
    this.quote,
    this.filterTicketIds,
  });

  @override
  State<BookingDetailsPage> createState() => _BookingDetailsPageState();
}

class _BookingDetailsPageState extends State<BookingDetailsPage>
    with WidgetsBindingObserver {
  QuoteEntity? _quote;
  BookingEntity? _currentBooking; // الحجز الحالي المعروض
  bool _isLoadingQuote = false;
  String? _quoteError;
  late final BookingCubit _bookingCubit;
  Timer? _paymentStatusTimer; // Timer للتحقق الدوري من حالة الدفع
  // ignore: unused_field
  bool _supportsSamsungPay = false;

  /// المبلغ المطلوب دفعه بعد الخصم.
  /// نفضّل سعر الـ quote (المبلغ المعتمد الذي رآه العميل بعد الكوبون)،
  /// وإلا نحسب السعر الصافي من الحجز (الأصلي - الخصم).
  double get _payableAmount => _quote?.totalPrice ?? _currentBooking!.netPrice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // تسجيل المراقب
    _currentBooking = widget.booking;
    _quote = widget.quote;
    _bookingCubit = sl<BookingCubit>();
    _loadSamsungPayAvailability();
    // إذا لم يكن هناك quote، نحاول جلبها بعد تهيئة الواجهة
    if (_quote == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadQuote();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); // إزالة المراقب
    // إلغاء Timer عند إغلاق الصفحة
    _paymentStatusTimer?.cancel();
    _paymentStatusTimer = null;
    // لا نحذف BookingCubit لأنه مسجل كـ factory في GetIt
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عند العودة للتطبيق (resumed) نحاول تحديث حالة الحجز
    // هذا مفيد عند العودة من عملية الدفع في المتصفح
    if (state == AppLifecycleState.resumed) {
      _refreshBookingDetails();
    }
  }

  Future<void> _refreshBookingDetails({bool announcePaid = true}) async {
    try {
      // جلب بيانات الحجز المحدثة
      final updatedBooking = await BookingsApi().getBookingById(
        widget.booking.id,
      );
      if (mounted) {
        final previousStatus = (_currentBooking ?? widget.booking).status
            .toLowerCase();
        setState(() {
          _currentBooking = updatedBooking;
        });

        // إذا تغيرت الحالة إلى مدفوع، نعرض رسالة نجاح (مرة واحدة فقط)
        if (announcePaid &&
            previousStatus != 'confirmed' &&
            updatedBooking.status.toLowerCase() == 'confirmed') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('payment_success'.tr()),
              backgroundColor: _green,
            ),
          );
        }
      }
    } catch (e) {}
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

  Future<void> _loadQuote() async {
    if (_isLoadingQuote) return;

    final isPast = _currentBooking!.startTime.isBefore(DateTime.now());
    final isConfirmed = _currentBooking!.status.toLowerCase() == 'confirmed';
    if (isPast && isConfirmed) {
      // لا حاجة لجلب تفاصيل السعر لحجز مؤكد في الماضي، سيتم عرض البديل تلقائياً
      return;
    }

    setState(() {
      _isLoadingQuote = true;
    });

    try {
      await _bookingCubit.getQuote(
        branchId: _currentBooking!.branchId,
        startTime: _currentBooking!.startTime,
        durationHours: _currentBooking!.durationHours,
        persons: _currentBooking!.persons,
        addOns: null, // BookingEntity لا يحتوي على addOns
        couponCode: _currentBooking!.couponCode,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingQuote = false;
        });
      }
    }
  }

  Future<void> _shareBooking(BuildContext context) async {
    // مشاركة مختصرة لتفاصيل الحجز
    final msg =
        '${'booking_details'.tr()} - ${'hall'.tr()}: ${'hall'.tr()} | ${'date_time'.tr()}: ${DateFormat('yyyy-MM-dd HH:mm').format(_currentBooking!.startTime)} | ${'duration'.tr()}: ${_currentBooking!.durationHours} ${'hours'.tr()}';
    try {
      await Share.share(msg);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('unknown_error'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = _currentBooking!;
    final status = booking.status.toLowerCase();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopBar(onShare: () => _shareBooking(context)),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // الملصق: التاريخ والحالة والمعلومات الأساسية
                      _EventPoster(
                            booking: booking,
                            onShowReason: () =>
                                _showCancellationReason(context, booking),
                          )
                          .animate()
                          .fadeIn(duration: 320.ms)
                          .slideY(begin: 0.06, end: 0),
                      const SizedBox(height: 22),

                      // تفاصيل التسعير
                      _SectionTag(emoji: '💰', title: 'price_breakdown'.tr()),
                      _PlayfulCards(child: _buildPriceSection(context)),
                      const SizedBox(height: 14),

                      // معلومات إضافية
                      _buildAdditionalInfoCard(context, booking),
                      const SizedBox(height: 16),

                      // الفاتورة الإلكترونية (زاتكا) - تظهر فقط بعد الدفع وصدور الفاتورة
                      if (status == 'confirmed')
                        _PlayfulCards(
                          child: EInvoiceCard(recordId: booking.id),
                        ),

                      // التذاكر الخاصة بهذا الحجز فقط
                      _buildTicketsSection(
                        context,
                        booking,
                        widget.filterTicketIds,
                      ),

                      // إظهار ملاحظة عدم إتاحة التذاكر قبل الدفع
                      if (status == 'pending') ...[
                        const _PendingNote(),
                        const SizedBox(height: 18),
                      ],

                      // أزرار الإجراءات
                      _buildActionButtons(context, booking),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPriceSection(BuildContext context) {
    return BlocProvider.value(
      value: _bookingCubit,
      child: BlocConsumer<BookingCubit, BookingState>(
        listener: (context, state) {
          // تحديث الـ state المحلي عند تغيير الـ state
          if (state is QuoteLoaded) {
            if (mounted && _quote != state.quote) {
              setState(() {
                _quote = state.quote;
                _isLoadingQuote = false;
              });
            }
          } else if (state is QuoteError) {
            if (mounted) {
              setState(() {
                _isLoadingQuote = false;
                _quoteError = state.message;
              });
            }
          }
        },
        builder: (context, state) {
          // استخدام الـ state من BlocBuilder مباشرة
          QuoteEntity? displayQuote = _quote;
          bool displayIsLoading = _isLoadingQuote;
          String? displayError = _quoteError;

          if (state is QuoteLoaded) {
            displayQuote = state.quote;
            displayIsLoading = false;
            displayError = null;
            // مسح رسالة الخطأ عند نجاح الجلب
            if (_quoteError != null) {
              _quoteError = null;
            }
          } else if (state is QuoteLoading) {
            displayIsLoading = true;
            displayError = null;
          } else if (state is QuoteError) {
            displayIsLoading = false;
            displayError = state.message;
            // تحديث _quoteError في الـ state المحلي
            if (_quoteError != state.message) {
              _quoteError = state.message;
            }
          }

          final bool isPast = _currentBooking!.startTime.isBefore(
            DateTime.now(),
          );
          final bool isConfirmed =
              _currentBooking!.status.toLowerCase() == 'confirmed';
          // نعرض السعر الإجمالي كبديل إذا كان هناك خطأ، أو إذا كان الحجز في الماضي ومؤكداً
          final bool forceFallback = isPast && isConfirmed;

          // إذا كان هناك خطأ أو فرضنا البديل، نعرض السعر الإجمالي من الحجز
          if ((forceFallback ||
                  (displayError != null && displayError.isNotEmpty)) &&
              displayQuote == null) {
            final bool showErrorMessage =
                displayError != null && displayError.isNotEmpty && !isConfirmed;

            return _FallbackPrice(
              error: showErrorMessage ? displayError : null,
              amount: '${_payableAmount.toStringAsFixed(2)} ${'currency'.tr()}',
            );
          }

          return PriceBreakdownCard(
            quote: displayQuote,
            isLoading: displayIsLoading,
            durationHours: _currentBooking!.durationHours,
          );
        },
      ),
    );
  }

  Widget _buildAdditionalInfoCard(BuildContext context, BookingEntity booking) {
    final lang = context.locale.languageCode;
    final rows = <Widget>[
      // كود الخصم
      if (booking.couponCode != null)
        _FineRow(
          emoji: '🏷️',
          label: 'coupon_code'.tr(),
          value: '\u2066${booking.couponCode!}\u2069',
          color: _green,
        ),
      // مبلغ الخصم
      if (booking.discountAmount != null && booking.discountAmount! > 0)
        _FineRow(
          emoji: '✂️',
          label: 'discount_amount'.tr(),
          value:
              '${booking.discountAmount!.toStringAsFixed(2)} ${'currency'.tr()}',
          color: _green,
        ),
      // الطلبات الخاصة
      if (booking.specialRequests != null &&
          booking.specialRequests!.isNotEmpty)
        _FineRow(
          emoji: '💬',
          label: 'special_requests'.tr(),
          value: booking.specialRequests!,
        ),
      // رقم الهاتف
      if (booking.contactPhone != null && booking.contactPhone!.isNotEmpty)
        _FineRow(
          emoji: '📞',
          label: 'contact_phone'.tr(),
          value: '\u2066${booking.contactPhone!}\u2069',
        ),
      // تاريخ الإنشاء
      _FineRow(
        emoji: '🗓️',
        label: 'created_at'.tr(),
        value: _stamp(booking.createdAt, lang),
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('📝', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text(
                'additional_information'.tr(),
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _peach),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, BookingEntity booking) {
    // لم نعد ننتقل لصفحة عامة؛ نعرض التذاكر هنا مباشرة
    // زر الإلغاء (إذا كان الحجز قابل للإلغاء)
    if (booking.status.toLowerCase() != 'pending') {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RewardChoiceCard(
          branchId: booking.branchId,
          productType: 'ticket',
          quantity: booking.persons,
          amount: _payableAmount,
        ),
        const SizedBox(height: 12),
        // زر الدفع الآن مع اختيار طريقة الدفع
        _EmberButton(
          icon: Iconsax.card,
          label: 'pay_now'.tr(),
          onTap: () => _showPaymentMethodDialog(context),
        ),
        const SizedBox(height: 12),
        _GhostButton(
          icon: Iconsax.close_circle,
          label: 'cancel_booking'.tr(),
          onTap: () {
            // إذا كان الحجز pending (غير مدفوع)، السماح بالإلغاء بدون قيود
            final isUnpaid = _currentBooking!.status.toLowerCase() == 'pending';

            if (!isUnpaid) {
              // للحجوزات المدفوعة (confirmed)، تطبيق قيد 24 ساعة
              final now = DateTime.now();
              final hoursUntil = _currentBooking!.startTime
                  .difference(now)
                  .inHours;
              if (hoursUntil < 24) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      // رسالة عربية واضحة لحالة أقل من 24 ساعة
                      'cannot_cancel_before_24h'.tr(),
                    ),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }
            }
            _showCancelBookingDialog(context);
          },
        ),
      ],
    );
  }

  Widget _buildTicketsSection(
    BuildContext context,
    BookingEntity booking,
    Set<String>? filterTicketIds,
  ) {
    // عرض تذاكر هذا الحجز فقط
    final ds = TicketsRemoteDataSourceImpl(dio: DioClient.instance);
    final Future<List<TicketModel>> ticketsFuture = ds.getBookingTickets(
      booking.id,
    );

    if (booking.status.toLowerCase() == 'pending') {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: FutureBuilder<List<TicketModel>>(
        future: ticketsFuture,
        builder: (context, snapshot) {
          final done = snapshot.connectionState == ConnectionState.done;
          final tickets = snapshot.data ?? const <TicketModel>[];

          // Filter tickets strictly by provided ticket IDs (if any)
          final List<TicketModel> myTickets =
              filterTicketIds != null && filterTicketIds.isNotEmpty
              ? tickets.where((t) => filterTicketIds.contains(t.id)).toList()
              : tickets; // عرض كل تذاكر الحجز افتراضيًا

          final Widget body;
          if (!done) {
            body = const _TicketSkeleton();
          } else if (snapshot.hasError) {
            body = _InlineNote(
              emoji: '😕',
              text: snapshot.error.toString(),
              color: _ember.last,
            );
          } else if (myTickets.isEmpty) {
            body = _InlineNote(
              emoji: '🎫',
              text: 'no_tickets'.tr(),
              color: _brown,
            );
          } else {
            body = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: myTickets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final t = myTickets[index];
                return ModernTicketWidget(
                      ticketId: t.id,
                      status: t.status,
                      personNumber: index + 1,
                      totalPersons: myTickets.length,
                      holderName: t.holderName,
                      holderPhone: t.holderPhone,
                      validFrom: t.validFrom,
                      validUntil: t.validUntil,
                      createdAt: t.createdAt,
                      onViewQr: () async {
                        final qr = await ds.getTicketQr(t.id);
                        if (!context.mounted) return;
                        _showQrBottomSheet(context, qr, t.id);
                      },
                      onCopyId: () async {
                        await Clipboard.setData(ClipboardData(text: t.id));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text('copied'.tr())));
                      },
                      onShare: () async {
                        try {
                          HapticFeedback.selectionClick();
                          final qr = await ds.getTicketQr(t.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('share'.tr())));
                          await shareTicketQrPreferWhatsApp(
                            context: context,
                            ticketId: t.id,
                            qrData: qr,
                          );
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('unknown_error'.tr())),
                          );
                        }
                      },
                    )
                    .animate(delay: (60 * (index % 8)).ms)
                    .fadeIn(duration: 260.ms)
                    .slideX(begin: 0.05, end: 0);
              },
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionTag(
                emoji: '🎟️',
                title: 'tickets'.tr(),
                subtitle: 'tap_to_view_qr'.tr(),
                count: done && !snapshot.hasError && myTickets.isNotEmpty
                    ? myTickets.length
                    : null,
              ),
              body,
            ],
          );
        },
      ),
    );
  }

  void _showQrBottomSheet(
    BuildContext context,
    String qrData,
    String ticketId,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('🎟️', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'qr_code'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                  ),
                  _SquareButton(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: _peach, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: _ember.first.withValues(alpha: 0.15),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: _buildQrWidget(qrData),
                ),
              ),
              const SizedBox(height: 18),
              _GhostButton(
                icon: Iconsax.export_1,
                label: 'share'.tr(),
                onTap: () async {
                  try {
                    HapticFeedback.selectionClick();
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('share'.tr())));
                    await shareTicketQrPreferWhatsApp(
                      context: context,
                      ticketId: ticketId,
                      qrData: qrData,
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('unknown_error'.tr())),
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              Text(
                '🔒 ${'do_not_share_qr_warning'.tr()}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _brown,
                  height: 1.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // عنصر بسيط لعرض QR إما Data URL صورة أو نص
  // يستخدم محليًا لعرض QR ضمن تفاصيل الحجز
  Widget _buildQrWidget(String data) {
    if (data.startsWith('data:image')) {
      try {
        final payload = data.split(',').last;
        return Image.memory(
          base64Decode(payload),
          width: 200,
          height: 200,
          fit: BoxFit.contain,
        );
      } catch (_) {
        return SelectableText(data);
      }
    }
    return SelectableText(data);
  }

  void _showCancellationReason(BuildContext context, BookingEntity booking) {
    showDialog(
      context: context,
      builder: (context) => _PlayfulDialog(
        emoji: '🚫',
        title: 'cancellation_reason'.tr(),
        body: Text(
          booking.cancellationReason ?? 'no_reason_provided'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _brown,
            height: 1.6,
          ),
        ),
        actions: [
          Expanded(
            child: _EmberButton(
              label: 'close'.tr(),
              onTap: () => Navigator.pop(context),
              compact: true,
            ),
          ),
        ],
      ),
    );
  }

  void _showPaymentMethodDialog(BuildContext context) {
    final authState = context.read<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : null;
    final walletBalance = user?.wallet?.balance ?? 0.0;
    final hasEnoughBalance = walletBalance >= _payableAmount;

    showDialog(
      context: context,
      builder: (context) => _PlayfulDialog(
        emoji: '💳',
        title: 'select_payment_method'.tr(),
        body: BlocProvider(
          create: (_) {
            final cubit = GetIt.instance<WalletCubit>();
            if (cubit.state is WalletInitial) {
              cubit.loadWallet();
            }
            return cubit;
          },
          child: BlocBuilder<WalletCubit, WalletState>(
            builder: (context, walletState) {
              double currentBalance = walletBalance;
              bool currentHasEnoughBalance = hasEnoughBalance;

              if (walletState is WalletLoaded) {
                currentBalance = walletState.wallet.balance;
                currentHasEnoughBalance = currentBalance >= _payableAmount;
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Credit Card / Visa / Mastercard
                  _PayOption(
                    emoji: '💳',
                    title: 'credit_card'.tr(),
                    subtitle: 'visa_mastercard'.tr(),
                    onTap: () {
                      Navigator.pop(context);
                      // The page's context: this dialog's is gone once popped.
                      _processPayment(this.context, 'credit_card');
                    },
                  ),
                  const SizedBox(height: 10),
                  // Wallet
                  _PayOption(
                    emoji: '👛',
                    title: 'pay_with_wallet'.tr(),
                    subtitle: currentHasEnoughBalance
                        ? '${'wallet_balance'.tr()}: ${formatWalletMoney(currentBalance, 'currency'.tr())}'
                        : 'insufficient_balance'.tr(),
                    warn: !currentHasEnoughBalance,
                    onTap: currentHasEnoughBalance
                        ? () {
                            Navigator.pop(context);
                            _processPayment(this.context, 'wallet');
                          }
                        : null,
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          Expanded(
            child: _GhostButton(
              label: 'cancel'.tr(),
              onTap: () => Navigator.pop(context),
              compact: true,
            ),
          ),
        ],
      ),
    );

    // Load wallet balance
    if (GetIt.instance<WalletCubit>().state is WalletInitial) {
      GetIt.instance<WalletCubit>().loadWallet();
    }
  }

  void _processPayment(BuildContext context, String method) {
    try {
      payments_di.initPayments();
    } catch (_) {}

    final paymentCubit = payments_di.sl<PaymentCubit>();
    // حفظ context الصفحة الأصلية للعودة إليها بعد الدفع
    final pageContext = context;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => BlocProvider.value(
        value: paymentCubit,
        child: BlocConsumer<PaymentCubit, PaymentState>(
          listener: (dialogContext, state) async {
            if (state is PaymentIntentCreated) {
              if (method == 'wallet') {
                return;
              }

              final redirect = state.intent.redirectUrl;
              if (redirect != null && redirect.isNotEmpty) {
                Navigator.pop(dialogContext);

                if (pageContext.mounted) {
                  ScaffoldMessenger.of(pageContext).showSnackBar(
                    SnackBar(
                      content: Text('complete_payment_open_page'.tr()),
                      duration: const Duration(seconds: 5),
                      backgroundColor: Colors.blue,
                    ),
                  );
                }
              } else if (method == 'samsung_pay' ||
                  state.intent.isEmbeddedWalletFlow) {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!pageContext.mounted) return;
                  final payable = state.intent.amount ?? _payableAmount;
                  final paid = await Navigator.of(pageContext).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => SamsungPayPaymentPage(
                        bookingId: widget.booking.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                        walletSessionData: state.intent.walletSessionData,
                      ),
                    ),
                  );
                  if (!pageContext.mounted || paid != true) return;
                  await _refreshBookingDetails();
                });
              } else if (method == 'credit_card') {
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (!pageContext.mounted) return;
                  final payable = state.intent.amount ?? _payableAmount;
                  final paid = await Navigator.of(pageContext).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => BookingMoyasarPaymentPage(
                        bookingId: widget.booking.id,
                        paymentId: state.intent.paymentId,
                        amount: payable,
                      ),
                    ),
                  );
                  if (!pageContext.mounted) return;
                  if (paid == true) {
                    _paymentStatusTimer?.cancel();
                    _paymentStatusTimer = null;
                    ScaffoldMessenger.of(pageContext).showSnackBar(
                      SnackBar(
                        content: Text('payment_success'.tr()),
                        backgroundColor: _green,
                      ),
                    );
                    await _refreshBookingDetails(announcePaid: false);
                  }
                });
              } else {
                Navigator.pop(dialogContext);
              }
            } else if (state is PaymentSuccess) {
              // إلغاء Timer عند نجاح الدفع
              _paymentStatusTimer?.cancel();
              _paymentStatusTimer = null;

              Navigator.pop(dialogContext); // Close loading dialog

              // إظهار رسالة النجاح
              if (pageContext.mounted) {
                ScaffoldMessenger.of(pageContext).showSnackBar(
                  SnackBar(
                    content: Text('payment_success'.tr()),
                    backgroundColor: _green,
                  ),
                );
              }

              // تحديث بيانات الحجز في نفس الصفحة (بدون إغلاقها)
              await _refreshBookingDetails(announcePaid: false);
            } else if (state is PaymentFailure) {
              // إلغاء Timer عند فشل الدفع
              _paymentStatusTimer?.cancel();
              _paymentStatusTimer = null;

              Navigator.pop(dialogContext); // Close loading dialog
              if (pageContext.mounted) {
                ScaffoldMessenger.of(pageContext).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
          builder: (context, state) {
            final isLoading = state is PaymentLoading;
            return _BusyDialog(label: isLoading ? 'processing'.tr() : null);
          },
        ),
      ),
    );

    // Create payment intent and process
    paymentCubit.payForBooking(booking: _currentBooking!, method: method);
  }

  void _showCancelBookingDialog(BuildContext context) {
    // حفظ context الصفحة الأصلية
    final pageContext = context;
    showDialog(
      context: context,
      builder: (dialogContext) => _PlayfulDialog(
        emoji: '🗑️',
        title: 'cancel_booking'.tr(),
        body: Text(
          'cancel_booking_confirmation'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _brown,
            height: 1.6,
          ),
        ),
        actions: [
          Expanded(
            child: _GhostButton(
              label: 'no'.tr(),
              onTap: () => Navigator.pop(dialogContext),
              compact: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _EmberButton(
              label: 'yes'.tr(),
              compact: true,
              onTap: () async {
                Navigator.pop(dialogContext);
                // مؤشر انتظار
                showDialog(
                  context: pageContext,
                  barrierDismissible: false,
                  builder: (_) => const _BusyDialog(),
                );
                try {
                  await BookingsApi().cancelBooking(id: _currentBooking!.id);
                  if (!pageContext.mounted) return;
                  Navigator.pop(pageContext); // اغلاق مؤشر الانتظار

                  // التحقق من حالة الحجز لتحديد الرسالة المناسبة
                  final isUnpaid =
                      _currentBooking!.status.toLowerCase() == 'pending';

                  if (pageContext.mounted) {
                    ScaffoldMessenger.of(pageContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          isUnpaid
                              ? 'booking_deleted_successfully'.tr()
                              : 'booking_cancelled'.tr(),
                        ),
                        backgroundColor: _green,
                      ),
                    );
                  }
                  // العودة مع نتيجة true لتحديث البيانات في الصفحة السابقة
                  Navigator.of(pageContext).pop(true);
                } catch (e) {
                  if (!pageContext.mounted) return;
                  Navigator.pop(pageContext); // اغلاق مؤشر الانتظار
                  String message = e.toString();
                  if (e is DioException) {
                    final data = e.response?.data;
                    if (data is Map && data['message'] is String) {
                      final serverMsg = data['message'] as String;
                      if (serverMsg.contains('24 hours')) {
                        message = 'cannot_cancel_before_24h'.tr();
                      } else {
                        message = serverMsg;
                      }
                    }
                  }
                  if (pageContext.mounted) {
                    ScaffoldMessenger.of(pageContext).showSnackBar(
                      SnackBar(
                        content: Text(message),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Top bar ───────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onShare});

  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        children: [
          _SquareButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'booking_details'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          _SquareButton(icon: Iconsax.share, onTap: onShare),
        ],
      ),
    );
  }
}

/// White 44×44 rounded button with a peach border.
class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _peach, width: 1.5),
        ),
        child: Icon(icon, color: _ink, size: 20),
      ),
    );
  }
}

// ─────────────────────────────── Poster ───────────────────────────────

/// The booking as an event poster: an ember headline band holding the
/// tear-off calendar page, then the poster facts and price.
class _EventPoster extends StatelessWidget {
  const _EventPoster({required this.booking, required this.onShowReason});

  final BookingEntity booking;
  final VoidCallback onShowReason;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final meta = _statusMeta(booking.status);
    final branch = lang == 'ar'
        ? (booking.branchNameAr ?? booking.branchNameEn)
        : (booking.branchNameEn ?? booking.branchNameAr);
    final hasBranch = branch != null && branch.trim().isNotEmpty;
    final status = booking.status.toLowerCase();
    final upcoming =
        status == 'confirmed' && booking.startTime.isAfter(DateTime.now());
    final canExplain =
        status == 'cancelled' && booking.cancellationReason != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Headline band ──
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: _ember,
              ),
            ),
            child: Stack(
              children: [
                // Confetti floating around the band.
                for (final c in const [
                  (e: '✨', s: 0.12, t: 10.0, size: 16.0),
                  (e: '🎈', s: 0.42, t: 66.0, size: 18.0),
                  (e: '🎉', s: 0.28, t: 112.0, size: 16.0),
                ])
                  PositionedDirectional(
                    end: 18 + c.s * 120,
                    top: c.t,
                    child: Text(c.e, style: TextStyle(fontSize: c.size))
                        .animate(onPlay: (a) => a.repeat(reverse: true))
                        .moveY(
                          begin: -3,
                          end: 3,
                          duration: (1000 + c.t * 6).ms,
                        ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _CalendarPage(date: booking.startTime),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'booking_information'.tr(),
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hasBranch ? branch : 'booking_details'.tr(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _BandChip(text: '🕒 ${_clock(booking.startTime)}'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Status sticker + poster facts ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Row(
              children: [
                _StatusSticker(
                  emoji: meta.emoji,
                  label: meta.label,
                  color: meta.color,
                  onTap: canExplain ? onShowReason : null,
                ),
                const Spacer(),
                if (upcoming)
                  Text(
                    'booking_see_you'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _green,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: _PosterFact(
                    emoji: '⏱️',
                    label: 'duration'.tr(),
                    value: '${booking.durationHours} ${'hours'.tr()}',
                  ),
                ),
                Expanded(
                  child: _PosterFact(
                    emoji: '👥',
                    label: 'number_of_persons'.tr(),
                    value: '${booking.persons} ${'persons'.tr()}',
                  ),
                ),
              ],
            ),
          ),

          // ── Admission price strip ──
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Row(
              children: [
                const Text('🎟️', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'total_price'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _brown,
                    ),
                  ),
                ),
                ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: _ember).createShader(r),
                  child: Text(
                    '${booking.netPrice.toStringAsFixed(2)} ${'currency'.tr()}',
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A page torn from a desk calendar: binder rings, ember month header,
/// big day number and the weekday, with a curled corner.
class _CalendarPage extends StatelessWidget {
  const _CalendarPage({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;

    return SizedBox(
          width: 92,
          height: 110,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                top: 6,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        height: 28,
                        alignment: Alignment.center,
                        color: _sun,
                        child: Text(
                          DateFormat('MMMM', lang).format(date),
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${date.day}',
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                                height: 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('EEEE', lang).format(date),
                              maxLines: 1,
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: _brown,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Curled bottom corner.
              PositionedDirectional(
                end: 0,
                bottom: 0,
                child: ClipPath(
                  clipper: _CornerClipper(),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_peach, _ember.first.withValues(alpha: 0.5)],
                      ),
                    ),
                  ),
                ),
              ),
              // Binder rings.
              for (final x in const [24.0, 60.0])
                PositionedDirectional(
                  start: x,
                  top: 0,
                  child: Container(
                    width: 8,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _ink,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        )
        .animate()
        .rotate(begin: -0.03, end: -0.008, duration: 500.ms)
        .scale(
          begin: const Offset(0.85, 0.85),
          end: const Offset(1, 1),
          curve: Curves.easeOutBack,
        );
  }
}

/// Lower-right triangle for the calendar page curl.
class _CornerClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width, 0)
    ..lineTo(0, size.height)
    ..lineTo(0, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BandChip extends StatelessWidget {
  const _BandChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Status pasted onto the poster like a sticker; tappable when it can explain
/// itself (cancellation reason).
class _StatusSticker extends StatelessWidget {
  const _StatusSticker({
    required this.emoji,
    required this.label,
    required this.color,
    this.onTap,
  });

  final String emoji;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Transform.rotate(
        angle: -0.04,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                '${'booking_status'.tr()}: $label',
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 6),
                Icon(Iconsax.info_circle, size: 15, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PosterFact extends StatelessWidget {
  const _PosterFact({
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
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _peach.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 18)),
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
                    fontFamily: 'MontserratArabic',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _brown,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Sections ───────────────────────────────

class _SectionTag extends StatelessWidget {
  const _SectionTag({
    required this.emoji,
    required this.title,
    this.subtitle,
    this.count,
  });

  final String emoji;
  final String title;
  final String? subtitle;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 10),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _brown,
                    ),
                  ),
              ],
            ),
          ),
          if (count != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '×$count',
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Gives the shared Material cards (price breakdown, e-invoice) the page's
/// white-with-peach-border look without touching those widgets.
class _PlayfulCards extends StatelessWidget {
  const _PlayfulCards({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: _peach, width: 1.5),
          ),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: _ember.last),
        textTheme: theme.textTheme.apply(
          fontFamily: 'MontserratArabic',
          bodyColor: _ink,
          displayColor: _ink,
        ),
        iconTheme: const IconThemeData(color: _brown),
      ),
      child: child,
    );
  }
}

/// Booking total shown when no quote is available (or the booking is past).
class _FallbackPrice extends StatelessWidget {
  const _FallbackPrice({required this.error, required this.amount});

  final String? error;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // رسالة الخطأ (تُخفى للحجوزات المؤكدة)
          if (error != null) ...[
            _InlineNote(
              emoji: '⚠️',
              text: error!,
              color: const Color(0xFFB07800),
            ),
            const SizedBox(height: 12),
          ],
          // عرض السعر الإجمالي من الحجز كبديل
          Row(
            children: [
              Expanded(
                child: Text(
                  'total_price'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ),
              Text(
                amount,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: _ember.last,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FineRow extends StatelessWidget {
  const _FineRow({
    required this.emoji,
    required this.label,
    required this.value,
    this.color,
  });

  final String emoji;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _brown,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color ?? _ink,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNote extends StatelessWidget {
  const _InlineNote({
    required this.emoji,
    required this.text,
    required this.color,
  });

  final String emoji;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1.5),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingNote extends StatelessWidget {
  const _PendingNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _sun.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _sun, width: 1.5),
      ),
      child: Row(
        children: [
          const Text('⏳', style: TextStyle(fontSize: 22))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 900.ms),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'complete_payment_to_view_tickets'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Color(0xFF8A5A00),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketSkeleton extends StatelessWidget {
  const _TicketSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        2,
        (_) =>
            Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _peach, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 90,
                        margin: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _peach.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '🎟️',
                          style: TextStyle(fontSize: 26),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final w in [110.0, 150.0, 80.0])
                              Container(
                                width: w,
                                height: 10,
                                margin: const EdgeInsets.symmetric(vertical: 5),
                                decoration: BoxDecoration(
                                  color: _peach.withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
                .animate(onPlay: (c) => c.repeat())
                .shimmer(duration: 1200.ms, color: Colors.white),
      ),
    );
  }
}

// ─────────────────────────────── Buttons & dialogs ───────────────────────────────

class _EmberButton extends StatelessWidget {
  const _EmberButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: _ember),
          borderRadius: BorderRadius.circular(compact ? 16 : 20),
          boxShadow: compact
              ? null
              : [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: compact ? 14 : 16,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(compact ? 16 : 20),
          border: Border.all(color: _ember.first, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: _ember.last, size: 20),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: compact ? 14 : 15,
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

/// Cream dialog with a big emoji badge on top.
class _PlayfulDialog extends StatelessWidget {
  const _PlayfulDialog({
    required this.emoji,
    required this.title,
    required this.body,
    required this.actions,
  });

  final String emoji;
  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: _cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child:
                  Container(
                    width: 62,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: _peach, width: 2),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ).animate().scale(
                    begin: const Offset(0.6, 0.6),
                    end: const Offset(1, 1),
                    curve: Curves.easeOutBack,
                    duration: 380.ms,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 14),
            body,
            const SizedBox(height: 18),
            Row(children: actions),
          ],
        ),
      ),
    );
  }
}

class _PayOption extends StatelessWidget {
  const _PayOption({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.warn = false,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _peach.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: warn ? _ember.last : _brown,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                enabled ? Iconsax.arrow_left_2 : Iconsax.info_circle,
                size: 18,
                color: _ember.last,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small blocking dialog with an ember spinner (and an optional caption).
class _BusyDialog extends StatelessWidget {
  const _BusyDialog({this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _ember.last),
            if (label != null) ...[
              const SizedBox(height: 14),
              Material(
                type: MaterialType.transparency,
                child: Text(
                  label!,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
