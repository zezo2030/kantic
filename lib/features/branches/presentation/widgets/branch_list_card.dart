import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconsax/iconsax.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../home/domain/entities/branch_entity.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/welcome_offer.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _sun = Color(0xFFFFC23D);
const _ink = Color(0xFF2B1A0E);
const _violet = Color(0xFF7C4DFF);

/// Sticker-style branch card: big photo on top, chunky title and an ember
/// arrow orb, with a hard offset shadow that squishes when pressed.
class BranchListCard extends StatefulWidget {
  final BranchEntity branch;
  final VoidCallback? onTap;

  const BranchListCard({super.key, required this.branch, this.onTap});

  @override
  State<BranchListCard> createState() => _BranchListCardState();
}

class _BranchListCardState extends State<BranchListCard> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final branch = widget.branch;
    final String? img =
        branch.coverImage ??
        ((branch.images?.isNotEmpty ?? false) ? branch.images!.first : null);
    final displayName = context.locale.languageCode == 'ar'
        ? branch.nameAr
        : branch.nameEn;
    final isOpen = branch.status == 'active';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        margin: EdgeInsets.fromLTRB(18, 10 + (_pressed ? 4 : 0), 18, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFFFE3C7), width: 2),
          boxShadow: [
            BoxShadow(
              color: _ember.first.withValues(alpha: 0.22),
              offset: Offset(0, _pressed ? 2 : 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 158,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Hero(
                    tag: 'branch_image_${branch.id}',
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(26),
                      ),
                      child: _buildImage(img),
                    ),
                  ),
                  // Fade the photo's bottom into the card body.
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 48,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0x40000000)],
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: _StatusPill(open: isOpen),
                  ),
                  if (branch.rating != null && branch.rating! > 0)
                    PositionedDirectional(
                      top: 10,
                      end: 12,
                      child: _RatingSticker(rating: branch.rating!),
                    ),
                  if (branch.isDecorated == true)
                    PositionedDirectional(
                      bottom: 10,
                      start: 12,
                      child: _DecoratedChip(),
                    ),
                  PositionedDirectional(
                    bottom: 10,
                    end: 12,
                    child: BranchWelcomeBadge(branchId: branch.id),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _ember.first.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Iconsax.location5,
                                size: 11,
                                color: _ember.first,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                branch.location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'MontserratArabic',
                                  fontSize: 12.5,
                                  color: Color(0xFF8A6A4A),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _ember,
                      ),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: _ember.last.withValues(alpha: 0.35),
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    // Material arrows mirror themselves in RTL.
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
    );
  }

  Widget _buildImage(String? img) {
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _ember.first.withValues(alpha: 0.25),
            _ember.last.withValues(alpha: 0.12),
          ],
        ),
      ),
      child: Icon(
        Iconsax.gallery,
        size: 36,
        color: _ember.last.withValues(alpha: 0.35),
      ),
    );
    if (img == null || img.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: resolveFileUrl(img),
      fit: BoxFit.cover,
      placeholder: (c, u) => Container(color: const Color(0xFFFFEBD6))
          .animate(onPlay: (c) => c.repeat())
          .shimmer(duration: 1200.ms, color: Colors.white54),
      errorWidget: (c, u, e) => fallback,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) {
    final color = open ? const Color(0xFF00B894) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Color(0x30000000), offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .fade(begin: 0.3, end: 1, duration: 800.ms),
          const SizedBox(width: 5),
          Text(
            open ? 'open'.tr() : 'closed'.tr(),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ],
      ),
    );
  }
}

class _RatingSticker extends StatelessWidget {
  const _RatingSticker({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: _sun,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x40000000), offset: Offset(0, 3)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.star1, size: 13, color: _ink),
            const SizedBox(width: 3),
            Text(
              rating.toStringAsFixed(1),
              style: const TextStyle(
                color: _ink,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                fontFamily: 'MontserratArabic',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DecoratedChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: _violet,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Iconsax.magicpen5, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            'decorated'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ],
      ),
    );
  }
}
