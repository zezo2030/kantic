import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../branches/data/branches_api.dart';
import '../../../branches/data/branches_repository.dart';
import '../../../branches/presentation/cubit/branches_cubit.dart';
import '../../../branches/presentation/cubit/branches_state.dart';
import '../../domain/entities/branch_entity.dart';
import '../../domain/entities/offer_entity.dart';
import 'branch_details_page.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class BranchesWithOffersPage extends StatelessWidget {
  final List<OfferEntity> offers;
  final List<BranchEntity>? featuredBranches;

  const BranchesWithOffersPage({
    super.key,
    required this.offers,
    this.featuredBranches,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BranchesCubit(repository: BranchesRepositoryImpl(api: BranchesApi()))
            ..loadAll(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _cream,
          body: SafeArea(
            bottom: false,
            child: BlocBuilder<BranchesCubit, BranchesState>(
              builder: (context, branchesState) {
                // دمج الفروع المميزة مع جميع الفروع
                final allBranches = <BranchEntity>[];
                if (featuredBranches != null) {
                  allBranches.addAll(featuredBranches!);
                }
                if (branchesState.branches.isNotEmpty) {
                  // إضافة الفروع التي ليست في القائمة المميزة
                  for (final branch in branchesState.branches) {
                    if (!allBranches.any((b) => b.id == branch.id)) {
                      allBranches.add(branch);
                    }
                  }
                }

                // تجميع العروض حسب الفرع
                final Map<String, List<OfferEntity>> offersByBranch = {};

                // تجميع العروض حسب اسم الفرع
                for (final offer in offers) {
                  if (offer.branchName != null &&
                      offer.branchName!.isNotEmpty) {
                    // البحث عن الفرع الذي يطابق اسم العرض
                    BranchEntity? matchingBranch;
                    try {
                      matchingBranch = allBranches.firstWhere(
                        (branch) =>
                            branch.nameAr.toLowerCase().trim() ==
                                offer.branchName!.toLowerCase().trim() ||
                            branch.nameEn.toLowerCase().trim() ==
                                offer.branchName!.toLowerCase().trim(),
                      );
                    } catch (e) {
                      // لم يتم العثور على فرع مطابق
                      matchingBranch = null;
                    }

                    if (matchingBranch != null) {
                      if (!offersByBranch.containsKey(matchingBranch.id)) {
                        offersByBranch[matchingBranch.id] = [];
                      }
                      // تجنب إضافة نفس العرض مرتين
                      if (!offersByBranch[matchingBranch.id]!.any(
                        (o) => o.id == offer.id,
                      )) {
                        offersByBranch[matchingBranch.id]!.add(offer);
                      }
                    }
                  }
                }

                // إضافة الفروع التي لديها عروض في بياناتها (حتى لو لم تكن في قائمة العروض)
                for (final branch in allBranches) {
                  if (branch.offers != null && branch.offers!.isNotEmpty) {
                    if (!offersByBranch.containsKey(branch.id)) {
                      offersByBranch[branch.id] = [];
                    }
                  }
                }

                // تصفية الفروع التي لديها عروض فقط
                final branchesWithOffers = allBranches
                    .where(
                      (branch) =>
                          offersByBranch.containsKey(branch.id) &&
                          offersByBranch[branch.id]!.isNotEmpty,
                    )
                    .toList();

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: _TopBar()),
                    if (branchesState.loading && branchesWithOffers.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _StreetLoading(),
                      )
                    else if (branchesWithOffers.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ClosedStreet(),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: _StreetIntro(count: branchesWithOffers.length),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                        sliver: SliverList.builder(
                          itemCount: branchesWithOffers.length,
                          itemBuilder: (context, index) {
                            final branch = branchesWithOffers[index];
                            final branchOffers =
                                offersByBranch[branch.id] ?? [];

                            return Padding(
                                  padding: const EdgeInsets.only(bottom: 26),
                                  child: _Storefront(
                                    branch: branch,
                                    offers: branchOffers,
                                    stripeShift: index.isOdd,
                                    onBranchTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => BranchDetailsPage(
                                            branchId: branch.id,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                )
                                .animate(delay: (80 * index).ms)
                                .fadeIn(duration: 320.ms)
                                .slideY(begin: 0.08, end: 0);
                          },
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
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
              'offers'.tr(),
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

/// A short line under the title that invites a stroll down the street.
class _StreetIntro extends StatelessWidget {
  const _StreetIntro({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Row(
        children: [
          const Text('🛍️', style: TextStyle(fontSize: 30))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.03, end: 0.03, duration: 1200.ms),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'branches_with_offers_hint'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _brown,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _peach, width: 1.5),
            ),
            child: Text(
              '🏪 $count',
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One branch as a little shop: a hanging name board, a striped awning,
/// and a shop window with the offers inside.
class _Storefront extends StatelessWidget {
  final BranchEntity branch;
  final List<OfferEntity> offers;
  final bool stripeShift;
  final VoidCallback onBranchTap;

  const _Storefront({
    required this.branch,
    required this.offers,
    required this.stripeShift,
    required this.onBranchTap,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final branchName = isArabic ? branch.nameAr : branch.nameEn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: onBranchTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: _NameBoard(name: branchName)),
              const SizedBox(height: 6),
              SizedBox(
                height: 46,
                child: CustomPaint(painter: _AwningPainter(shift: stripeShift)),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(22),
            ),
            border: const Border(
              left: BorderSide(color: _peach, width: 2),
              right: BorderSide(color: _peach, width: 2),
              bottom: BorderSide(color: _peach, width: 2),
            ),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.1),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onTap: onBranchTap,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    _ShopWindow(url: branch.coverImage),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (branch.location.isNotEmpty) ...[
                            Text(
                              '📍 ${branch.location}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'MontserratArabic',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _brown,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          _DoorSign(count: offers.length),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _cream,
                        shape: BoxShape.circle,
                        border: Border.all(color: _peach, width: 1.5),
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: _ember.last,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const _ShelfLine(),
              const SizedBox(height: 12),
              ...offers.map((offer) => _OfferItem(offer: offer)),
            ],
          ),
        ),
      ],
    );
  }
}

class _NameBoard extends StatelessWidget {
  const _NameBoard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _peach, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: _ink,
        ),
      ),
    );
  }
}

/// Ember and white stripes with a scalloped hem, like a shop awning.
class _AwningPainter extends CustomPainter {
  const _AwningPainter({required this.shift});

  /// Starts with a white stripe instead of an ember one, so neighbouring
  /// shops don't look copy-pasted.
  final bool shift;

  @override
  void paint(Canvas canvas, Size size) {
    const stripes = 10;
    final w = size.width;
    final sw = w / stripes;
    final r = sw / 2;
    final hem = size.height - r;

    final path = Path()
      ..moveTo(0, 10)
      ..quadraticBezierTo(0, 0, 10, 0)
      ..lineTo(w - 10, 0)
      ..quadraticBezierTo(w, 0, w, 10)
      ..lineTo(w, hem);
    for (var i = stripes - 1; i >= 0; i--) {
      path.arcTo(
        Rect.fromCircle(center: Offset(i * sw + r, hem), radius: r),
        0,
        math.pi,
        false,
      );
    }
    path.close();

    canvas.drawShadow(path, _ember.last.withValues(alpha: 0.5), 4, false);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _ember,
        ).createShader(Offset.zero & size),
    );
    final white = Paint()..color = Colors.white.withValues(alpha: 0.95);
    for (var i = shift ? 0 : 1; i < stripes; i += 2) {
      canvas.drawRect(Rect.fromLTWH(i * sw, 0, sw, size.height), white);
    }
    // A thin fold line where the awning meets the wall.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 5),
      Paint()..color = Colors.black.withValues(alpha: 0.08),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AwningPainter oldDelegate) => oldDelegate.shift != shift;
}

class _ShopWindow extends StatelessWidget {
  const _ShopWindow({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: _peach,
      child: Center(child: Text('🏬', style: TextStyle(fontSize: 34))),
    );
    return Container(
      width: 86,
      height: 86,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: url != null
            ? CachedNetworkImage(
                imageUrl: resolveFileUrl(url!),
                fit: BoxFit.cover,
                placeholder: (context, url) => ColoredBox(
                  color: _cream,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _ember.last,
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => fallback,
              )
            : fallback,
      ),
    );
  }
}

/// The "open for offers" sign that hangs on the shop door.
class _DoorSign extends StatelessWidget {
  const _DoorSign({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _ember),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '🏷️ ${'shop_offers_available'.tr(args: ['$count'])}',
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Dotted shelf edge between the shop front and its window display.
class _ShelfLine extends StatelessWidget {
  const _ShelfLine();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final n = (c.maxWidth / 10).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            n,
            (_) => Container(
              width: 5,
              height: 2,
              decoration: BoxDecoration(
                color: _peach,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// An offer on display in the shop window, with a price tag hanging off it.
class _OfferItem extends StatelessWidget {
  final OfferEntity offer;

  const _OfferItem({required this.offer});

  @override
  Widget build(BuildContext context) {
    final discountText = offer.discountType == 'percentage'
        ? '${offer.discountValue.toStringAsFixed(0)}%'
        : '${offer.discountValue.toStringAsFixed(0)} ${'riyal'.tr()}';

    const fallback = ColoredBox(
      color: _peach,
      child: Center(child: Text('🎁', style: TextStyle(fontSize: 24))),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 56,
              height: 56,
              child: offer.imageUrl != null
                  ? CachedNetworkImage(
                      imageUrl: resolveFileUrl(offer.imageUrl!),
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const ColoredBox(color: _peach),
                      errorWidget: (context, url, error) => fallback,
                    )
                  : fallback,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offer.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                if (offer.description != null &&
                    offer.description!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    offer.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
          const SizedBox(width: 8),
          _PriceTag(text: discountText),
        ],
      ),
    );
  }
}

class _PriceTag extends StatelessWidget {
  const _PriceTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.08,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 10, 6),
        decoration: BoxDecoration(
          color: _sun,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: _sun.withValues(alpha: 0.5),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              text,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreetLoading extends StatelessWidget {
  const _StreetLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🛒', style: TextStyle(fontSize: 54))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveX(begin: -10, end: 10, duration: 900.ms),
          const SizedBox(height: 16),
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: _ember.last,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClosedStreet extends StatelessWidget {
  const _ClosedStreet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              const Text('🏪', style: TextStyle(fontSize: 64)),
              PositionedDirectional(
                top: -10,
                end: -16,
                child: const Text('💤', style: TextStyle(fontSize: 26))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .moveY(begin: 2, end: -4, duration: 1100.ms)
                    .fade(begin: 0.5, end: 1),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'no_content_available'.tr(),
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
