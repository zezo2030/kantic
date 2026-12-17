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
const _green = Color(0xFF2E9E5B);

class OfferBranchesPage extends StatelessWidget {
  final OfferEntity offer;
  final List<BranchEntity>? featuredBranches;

  const OfferBranchesPage({
    super.key,
    required this.offer,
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

                // البحث عن الفروع التي تحتوي على هذا العرض
                final matchingBranches = <BranchEntity>[];

                // أولاً: البحث مباشرة من خلال branchId (الطريقة الأفضل والأدق)
                if (offer.branchId != null && offer.branchId!.isNotEmpty) {
                  for (final branch in allBranches) {
                    if (branch.id == offer.branchId) {
                      if (!matchingBranches.any((b) => b.id == branch.id)) {
                        matchingBranches.add(branch);
                      }
                      break; // وجدنا الفرع، لا حاجة للبحث أكثر
                    }
                  }
                }

                // ثانياً: البحث من خلال branchName في العرض (fallback)
                if (matchingBranches.isEmpty &&
                    offer.branchName != null &&
                    offer.branchName!.isNotEmpty) {
                  for (final branch in allBranches) {
                    if (branch.nameAr.toLowerCase().trim() ==
                            offer.branchName!.toLowerCase().trim() ||
                        branch.nameEn.toLowerCase().trim() ==
                            offer.branchName!.toLowerCase().trim()) {
                      if (!matchingBranches.any((b) => b.id == branch.id)) {
                        matchingBranches.add(branch);
                      }
                    }
                  }
                }

                // ثالثاً: البحث من خلال offers في بيانات الفرع (fallback)
                if (matchingBranches.isEmpty) {
                  for (final branch in allBranches) {
                    if (branch.offers != null && branch.offers!.isNotEmpty) {
                      bool hasOffer = false;
                      for (final offerData in branch.offers!) {
                        if (offerData is Map) {
                          // التحقق من تطابق العنوان أو المعرف
                          final offerTitle = offerData['title']?.toString();
                          final offerId = offerData['id']?.toString();
                          if ((offerTitle != null &&
                                  offerTitle.toLowerCase().trim() ==
                                      offer.title.toLowerCase().trim()) ||
                              (offerId != null && offerId == offer.id)) {
                            hasOffer = true;
                            break;
                          }
                        }
                      }
                      if (hasOffer &&
                          !matchingBranches.any((b) => b.id == branch.id)) {
                        matchingBranches.add(branch);
                      }
                    }
                  }
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _TopBar(offerTitle: offer.title)),
                    if (branchesState.loading && matchingBranches.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _Departing(),
                      )
                    else if (matchingBranches.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _NoDestinations(),
                      )
                    else ...[
                      SliverToBoxAdapter(child: _OfferPostcard(offer: offer)),
                      SliverToBoxAdapter(
                        child: _PickHeader(count: matchingBranches.length),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                        sliver: SliverList.builder(
                          itemCount: matchingBranches.length,
                          itemBuilder: (context, index) {
                            final branch = matchingBranches[index];
                            return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: _DestinationTile(
                                    branch: branch,
                                    number: index + 1,
                                    onTap: () {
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
                                .animate(delay: (90 * index).ms)
                                .fadeIn(duration: 320.ms)
                                .scaleXY(
                                  begin: 0.94,
                                  end: 1,
                                  curve: Curves.easeOutBack,
                                );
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
  const _TopBar({required this.offerTitle});

  final String offerTitle;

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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                Text(
                  'branches'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _brown,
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

/// The offer as a small postcard with a sun-coloured discount stamp.
class _OfferPostcard extends StatelessWidget {
  const _OfferPostcard({required this.offer});

  final OfferEntity offer;

  @override
  Widget build(BuildContext context) {
    final discount = offer.discountType == 'percentage'
        ? '${offer.discountValue.toStringAsFixed(0)}% ${'off'.tr()}'
        : '${offer.discountValue.toStringAsFixed(0)} ${'riyal'.tr()} ${'off'.tr()}';

    const fallback = ColoredBox(
      color: _peach,
      child: Center(child: Text('🎁', style: TextStyle(fontSize: 32))),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _peach, width: 2),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 76,
                    height: 76,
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
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 54),
                        child: Text(
                          offer.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ),
                      if (offer.description != null &&
                          offer.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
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
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: _ember),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          discount,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 12.5,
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
          ),
          PositionedDirectional(
            top: -10,
            end: 10,
            child: Transform.rotate(
              angle: 0.18,
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _sun,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: _sun.withValues(alpha: 0.5),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Text('🎉', style: TextStyle(fontSize: 24)),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: -0.1, end: 0);
  }
}

class _PickHeader extends StatelessWidget {
  const _PickHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          const Text('🧳', style: TextStyle(fontSize: 26))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -2, end: 2, duration: 900.ms),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'select_branch'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                Text(
                  'offer_branches_hint'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _brown,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: _ember),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 14,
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

/// A branch as a travel destination: a big photo tile with its number,
/// area, status and rating stuck on as chips.
class _DestinationTile extends StatelessWidget {
  final BranchEntity branch;
  final int number;
  final VoidCallback onTap;

  const _DestinationTile({
    required this.branch,
    required this.number,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final branchName = isArabic ? branch.nameAr : branch.nameEn;
    final isOpen = branch.status == 'active';

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_peach, _sun.withValues(alpha: 0.7), _ember.first],
        ),
      ),
      child: const Align(
        alignment: AlignmentDirectional(0.6, -0.3),
        child: Text('🎡', style: TextStyle(fontSize: 64)),
      ),
    );

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        height: 184,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _peach, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _ember.first.withValues(alpha: 0.14),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (branch.coverImage != null)
                CachedNetworkImage(
                  imageUrl: resolveFileUrl(branch.coverImage!),
                  fit: BoxFit.cover,
                  placeholder: (context, url) =>
                      const ColoredBox(color: _peach),
                  errorWidget: (context, url, error) => fallback,
                )
              else
                fallback,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1],
                    colors: [
                      _ink.withValues(alpha: 0),
                      _ink.withValues(alpha: 0.78),
                    ],
                  ),
                ),
              ),
              PositionedDirectional(
                top: 10,
                start: 10,
                child: _Badge(
                  fill: Colors.white,
                  child: Text(
                    '📍 $number',
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ),
              ),
              if (branch.rating != null)
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: _Badge(
                    fill: _sun,
                    child: Text(
                      '⭐ ${branch.rating!.toStringAsFixed(1)}'
                      '${branch.reviewsCount != null ? ' (${branch.reviewsCount})' : ''}',
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                start: 14,
                end: 14,
                bottom: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            branchName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (branch.location.isNotEmpty)
                                _GlassChip(
                                  label: '🗺️ ${branch.location}',
                                  maxWidth: 170,
                                ),
                              _GlassChip(
                                label: isOpen ? 'open'.tr() : 'closed'.tr(),
                                dot: isOpen ? _green : Colors.redAccent,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: _ember),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.fill, required this.child});

  final Color fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label, this.dot, this.maxWidth});

  final String label;
  final Color? dot;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Departing extends StatelessWidget {
  const _Departing();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🧳', style: TextStyle(fontSize: 54))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -6, end: 4, duration: 600.ms),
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

class _NoDestinations extends StatelessWidget {
  const _NoDestinations();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _peach, width: 2),
            ),
            child: const Text('🏝️', style: TextStyle(fontSize: 54)),
          ).animate().scaleXY(begin: 0.6, end: 1, curve: Curves.easeOutBack),
          const SizedBox(height: 18),
          Text(
            'no_branches_with_location'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'no_content_available'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}
