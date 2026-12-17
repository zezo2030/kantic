import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/di/auth_injection.dart';
import '../../data/models/offer_booking_model.dart';
import '../cubit/my_offer_bookings_cubit.dart';
import '../utils/offer_addons_display.dart';
import 'offer_booking_details_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

String _money(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

String _currency(OfferBookingModel b) =>
    b.offerSnapshot['currency']?.toString() ?? 'SAR';

/// Same paid states the booking details page accepts.
bool _isPaid(OfferBookingModel b) => const {
  'paid',
  'completed',
  'success',
  'succeeded',
  'complete',
}.contains(b.paymentStatus.toLowerCase().trim());

Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'active':
      return _ember.last;
    case 'completed':
      return _green;
    case 'cancelled':
      return _brown;
    default:
      return const Color(0xFFE09A00);
  }
}

class MyOfferBookingsPage extends StatelessWidget {
  const MyOfferBookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<MyOfferBookingsCubit>()..refresh(),
      child: const _MyOfferBookingsView(),
    );
  }
}

class _MyOfferBookingsView extends StatefulWidget {
  const _MyOfferBookingsView();

  @override
  State<_MyOfferBookingsView> createState() => _MyOfferBookingsViewState();
}

class _MyOfferBookingsViewState extends State<_MyOfferBookingsView> {
  /// Selected status filter; null shows everything.
  String? _status;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<MyOfferBookingsCubit, MyOfferBookingsState>(
            builder: (context, state) {
              final cubit = context.read<MyOfferBookingsCubit>();
              final all = state is MyOfferBookingsLoaded
                  ? state.items
                  : const <OfferBookingModel>[];
              final statuses = {
                for (final b in all) b.status.toLowerCase(),
              }.toList();
              final status = statuses.contains(_status) ? _status : null;
              final items = status == null
                  ? all
                  : all.where((b) => b.status.toLowerCase() == status).toList();
              final hasMore =
                  state is MyOfferBookingsLoaded &&
                  state.page < state.totalPages;

              return RefreshIndicator(
                color: _ember.last,
                onRefresh: () async => cubit.refresh(),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: _TopBar()),
                    if (state is MyOfferBookingsLoading ||
                        state is MyOfferBookingsInitial)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(color: _ember.last),
                        ),
                      )
                    else if (state is MyOfferBookingsError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ErrorState(
                          message: state.message,
                          onRetry: cubit.refresh,
                        ),
                      )
                    else if (all.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(),
                      )
                    else ...[
                      SliverToBoxAdapter(child: _SpendBanner(items: all)),
                      if (statuses.length > 1)
                        SliverToBoxAdapter(
                          child: _StatusFilter(
                            statuses: statuses,
                            selected: status,
                            onChanged: (s) {
                              HapticFeedback.selectionClick();
                              setState(() => _status = s);
                            },
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        sliver: SliverList.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 22),
                          itemBuilder: (context, i) =>
                              _Receipt(
                                    booking: items[i],
                                    tilt: i.isEven ? -0.008 : 0.008,
                                  )
                                  .animate(delay: (70 * (i % 10)).ms)
                                  .fadeIn(duration: 300.ms)
                                  .slideY(begin: 0.15, end: 0),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                          child: hasMore
                              ? _LoadMore(onTap: cubit.loadMore)
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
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
              'my_offer_bookings'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const Text('🧾', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -3, end: 3, duration: 1100.ms),
        ],
      ),
    );
  }
}

/// Ember banner totalling what the user has spent on offers.
class _SpendBanner extends StatelessWidget {
  const _SpendBanner({required this.items});

  final List<OfferBookingModel> items;

  @override
  Widget build(BuildContext context) {
    final counted = items
        .where((b) => b.status.toLowerCase() != 'cancelled')
        .toList();
    final spent = counted.fold<double>(0, (s, b) => s + b.totalPrice);
    final paid = items.where(_isPaid).length;

    return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: _ember,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: _ember.last.withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'offers_total_spent'.tr(),
                      style: TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _money(spent),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            _currency(items.first).tr(),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: _sun,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _BannerChip(
                    text: 'offers_bookings_count'.tr(args: ['${items.length}']),
                  ),
                  const SizedBox(height: 6),
                  _BannerChip(text: '✓ ${'paid'.tr()} $paid'),
                ],
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 300.ms)
        .scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1));
  }
}

class _BannerChip extends StatelessWidget {
  const _BannerChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({
    required this.statuses,
    required this.selected,
    required this.onChanged,
  });

  final List<String> statuses;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(String? value, String label, Color color) {
      final on = selected == value;
      return GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsetsDirectional.only(end: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: on ? color : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? color : _peach, width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: on ? Colors.white : _brown,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          chip(null, 'all'.tr(), _ink),
          for (final s in statuses) chip(s, s.tr(), _statusColor(s)),
        ],
      ),
    );
  }
}

/// A booking printed as a shop receipt with a torn zigzag bottom.
class _Receipt extends StatelessWidget {
  const _Receipt({required this.booking, required this.tilt});

  final OfferBookingModel booking;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final currency = _currency(b).tr();
    final status = _statusColor(b.status);
    final lines = effectiveBookingAddOnRows(b);
    final shown = lines.take(3).toList();
    final paid = _isPaid(b);
    final discount = b.subtotal + b.addonsTotal - b.totalPrice;
    final image = b.offerSnapshot['imageUrl']?.toString();
    final shortId = b.id.length > 8 ? b.id.substring(0, 8) : b.id;

    return Transform.rotate(
      angle: tilt,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OfferBookingDetailsPage(bookingId: b.id),
            ),
          );
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: _brown.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipPath(
            clipper: _ZigzagClipper(),
            child: Container(
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Coloured status strip across the top edge.
                  Container(height: 6, color: status),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _Thumb(url: image),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.title.isEmpty ? '—' : b.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: _ink,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '#$shortId',
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.5,
                                      color: _brown,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _Stamp(label: b.status.tr(), color: status),
                          ],
                        ),
                        const _DottedRule(),
                        _Line(
                          label: 'offer_receipt_base'.tr(),
                          value: '${_money(b.subtotal)} $currency',
                        ),
                        for (final m in shown)
                          _Line(
                            label: '+ ${offerAddOnLineLabel(m)}',
                            value: offerAddOnLineTotal(m) > 0
                                ? '${_money(offerAddOnLineTotal(m))} $currency'
                                : '—',
                            muted: true,
                          ),
                        if (lines.length > shown.length)
                          _Line(
                            label: 'offer_receipt_more'.tr(
                              args: ['${lines.length - shown.length}'],
                            ),
                            value: '',
                            muted: true,
                          ),
                        if (discount > 0.009)
                          _Line(
                            label: 'discount'.tr(),
                            value: '- ${_money(discount)} $currency',
                            accent: _green,
                          ),
                        const _DottedRule(),
                        Row(
                          children: [
                            Text(
                              'total'.tr(),
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${_money(b.totalPrice)} $currency',
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: _ember.last,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: (paid ? _green : _sun).withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    paid
                                        ? Iconsax.tick_circle5
                                        : Iconsax.clock5,
                                    size: 14,
                                    color: paid
                                        ? _green
                                        : const Color(0xFFB07800),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    (paid
                                            ? 'paid'
                                            : b.paymentStatus.toLowerCase())
                                        .tr(),
                                    style: TextStyle(
                                      fontFamily: 'MontserratArabic',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: paid
                                          ? _green
                                          : const Color(0xFFB07800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'view_details'.tr(),
                              style: TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: _ember.last,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Iconsax.arrow_left_2,
                              size: 16,
                              color: _ember.last,
                              textDirection: Directionality.of(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const fallback = Center(child: Text('🎉', style: TextStyle(fontSize: 26)));
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null || url!.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: resolveFileUrl(url),
              fit: BoxFit.cover,
              placeholder: (_, __) => fallback,
              errorWidget: (_, __, ___) => fallback,
            ),
    );
  }
}

/// Status printed as a slightly rotated rubber stamp.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'MontserratArabic',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    this.muted = false,
    this.accent,
  });

  final String label;
  final String value;
  final bool muted;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: 'MontserratArabic',
      fontSize: 12.5,
      fontWeight: muted ? FontWeight.w600 : FontWeight.w800,
      color: accent ?? (muted ? _brown : _ink),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: 10),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _DottedRule extends StatelessWidget {
  const _DottedRule();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = (c.maxWidth / 8).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              n,
              (_) => Container(
                width: 3,
                height: 3,
                decoration: const BoxDecoration(
                  color: _peach,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Square top corners, torn zigzag bottom edge.
class _ZigzagClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 14.0;
    const depth = 8.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - depth);
    final teeth = (size.width / tooth).ceil();
    final step = size.width / teeth;
    for (var i = teeth; i > 0; i--) {
      final x = i * step;
      path
        ..lineTo(x - step / 2, size.height)
        ..lineTo(x - step, size.height - depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _LoadMore extends StatelessWidget {
  const _LoadMore({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _ember.first, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Iconsax.receipt_add, size: 18, color: _ember.last),
              const SizedBox(width: 8),
              Text(
                'load_more'.tr(),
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
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // A blank receipt.
          ClipPath(
                clipper: _ZigzagClipper(),
                child: Container(
                  width: 130,
                  height: 150,
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                  child: Column(
                    children: [
                      const Text('🧾', style: TextStyle(fontSize: 34)),
                      const SizedBox(height: 10),
                      for (final w in [70.0, 50.0, 80.0])
                        Container(
                          width: w,
                          height: 6,
                          margin: const EdgeInsets.only(bottom: 7),
                          decoration: BoxDecoration(
                            color: _peach,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1300.ms),
          const SizedBox(height: 22),
          Text(
            'offers_empty'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _brown,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.warning_2,
              size: 40,
              color: Colors.redAccent,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Iconsax.refresh, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'retry'.tr(),
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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
}
