import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:iconsax/iconsax.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../di/home_injection.dart';
import '../../domain/usecases/get_branch_details_usecase.dart';
import '../../domain/entities/branch_entity.dart';
import '../cubit/branch_details_cubit.dart';
import '../cubit/branch_details_state.dart';
import '../widgets/gallery_carousel_widget.dart';
import '../widgets/offers_section.dart';
import '../widgets/branch_commerce_section.dart';
import '../../../../core/widgets/welcome_offer.dart';
import '../widgets/hall_video_player.dart';
import '../../../branches/presentation/pages/branches_map_page.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../../core/widgets/reward_offer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/routes/app_route_generator.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _sun = Color(0xFFFFC23D);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _peach = Color(0xFFFFE3C7);
const _green = Color(0xFF00B894);

class BranchDetailsPage extends StatelessWidget {
  final String branchId;

  const BranchDetailsPage({super.key, required this.branchId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => BranchDetailsCubit(
            getBranchDetailsUseCase: sl<GetBranchDetailsUseCase>(),
          )..loadBranchDetails(branchId),
        ),
      ],
      child: BranchDetailsView(branchId: branchId),
    );
  }
}

class BranchDetailsView extends StatefulWidget {
  final String branchId;

  const BranchDetailsView({super.key, required this.branchId});

  @override
  State<BranchDetailsView> createState() => _BranchDetailsViewState();
}

class _BranchDetailsViewState extends State<BranchDetailsView> {
  bool _isWorkingHoursExpanded = false;
  bool _isAboutExpanded = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BranchDetailsCubit, BranchDetailsState>(
      builder: (context, state) {
        if (state is BranchDetailsLoading) {
          return Scaffold(
            backgroundColor: kPlayfulCream,
            body: Center(
              child: Icon(Iconsax.building_4, size: 54, color: _ember.first)
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(
                    begin: 0,
                    end: -12,
                    duration: 500.ms,
                    curve: Curves.easeOut,
                  )
                  .scaleXY(begin: 0.9, end: 1.1, duration: 500.ms),
            ),
          );
        }

        if (state is BranchDetailsError) {
          return Scaffold(
            backgroundColor: kPlayfulCream,
            body: SafeArea(
              child: Stack(
                children: [
                  PositionedDirectional(
                    top: 8,
                    start: 12,
                    child: _CircleButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                      light: true,
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE5E5),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                child: Icon(
                                  Iconsax.info_circle,
                                  size: 44,
                                  color: _ember.last,
                                ),
                              )
                              .animate()
                              .scaleXY(
                                begin: 0,
                                end: 1,
                                curve: Curves.elasticOut,
                                duration: 900.ms,
                              )
                              .then()
                              .shake(hz: 3, duration: 400.ms),
                          const SizedBox(height: 18),
                          Text(
                            state.message,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 22),
                          _GradientButton(
                            label: 'retry'.tr(),
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                            onTap: () => context
                                .read<BranchDetailsCubit>()
                                .loadBranchDetails(widget.branchId),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (state is BranchDetailsLoaded) {
          return Scaffold(
            backgroundColor: kPlayfulCream,
            body: _buildBranchDetails(context, state.branch),
          );
        }

        return const Scaffold(backgroundColor: kPlayfulCream);
      },
    );
  }

  String? _branchVideoCoverUrl(BranchEntity branch) {
    final raw = branch.videoCoverUrl;
    if (raw == null || raw.trim().isEmpty) return null;
    return resolveFileUrl(raw);
  }

  String? _hallVideoCoverUrl(BranchEntity branch) {
    if (branch.hallImages != null && branch.hallImages!.isNotEmpty) {
      return resolveFileUrl(branch.hallImages!.first);
    }
    final cover = branch.coverImage;
    if (cover != null && cover.trim().isNotEmpty) {
      return resolveFileUrl(cover);
    }
    return _branchVideoCoverUrl(branch);
  }

  String _displayName(BranchEntity branch) =>
      context.locale.languageCode == 'ar' ? branch.nameAr : branch.nameEn;

  String? _description(BranchEntity branch) {
    final ar = branch.descriptionAr, en = branch.descriptionEn;
    final preferred = context.locale.languageCode == 'ar' ? ar : en;
    final value = (preferred != null && preferred.trim().isNotEmpty)
        ? preferred
        : (ar ?? en);
    return value == null || value.trim().isEmpty ? null : value.trim();
  }

  void _openMap(BranchEntity branch) {
    if (branch.latitude == null || branch.longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('branch_coordinates_unavailable'.tr())),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            BranchesMapPage(branches: [branch], focusBranchId: branch.id),
      ),
    );
  }

  Future<void> _launch(Uri uri, String failureKey) async {
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failureKey.tr())));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('error_occurred'.tr())));
      }
    }
  }

  void _call(BranchEntity branch) => _launch(
    Uri.parse('tel:${branch.contactPhone}'),
    'could_not_launch_phone',
  );

  void _whatsapp(BranchEntity branch) {
    var digits = (branch.whatsappPhone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.isEmpty) return;
    final message = Uri.encodeComponent(
      'مرحباً، أريد الاستفسار عن فرع ${_displayName(branch)}',
    );
    _launch(
      Uri.parse('https://wa.me/$digits?text=$message'),
      'cannot_open_whatsapp',
    );
  }

  /// Today's entry from the branch schedule as (hours label, open now?).
  ({String label, bool open, bool closed})? _today(BranchEntity branch) {
    final hours = branch.workingHours;
    if (hours == null || hours.isEmpty) return null;
    final entry = _sortWorkingHoursByToday(hours).first;
    final raw = _formatWorkingHours(entry.value);
    final closed = raw == 'closed'.tr();
    return (
      label: closed ? raw : _convertTo12HourRange(raw),
      open: !closed && _isCurrentlyOpen(raw),
      closed: closed,
    );
  }

  Widget _buildBranchDetails(BuildContext context, BranchEntity branch) {
    final description = _description(branch);
    final hasWhatsapp = (branch.whatsappPhone ?? '')
        .replaceAll(RegExp(r'\D'), '')
        .isNotEmpty;
    final hasPhone =
        branch.contactPhone != null && branch.contactPhone!.isNotEmpty;

    var order = 0;
    // Staggers each section's entrance in the order it appears.
    Widget section(Widget child) {
      final delay = (90 * order++).clamp(0, 600).ms;
      return child
          .animate()
          .fadeIn(delay: delay, duration: 400.ms)
          .slideY(
            begin: 0.12,
            end: 0,
            delay: delay,
            curve: Curves.easeOutCubic,
          );
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        _buildHeader(context, branch),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 28),
            child: _buildQuickFacts(branch),
          ),
        ),
        SliverToBoxAdapter(
          child: RewardRulesBanner(
            branchId: branch.id,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (description != null)
                section(
                  _buildSectionLayout(
                    title: 'about_branch'.tr(),
                    icon: Iconsax.info_circle,
                    child: _buildAbout(description),
                  ),
                ),

              if (branch.videoUrl != null && branch.videoUrl!.isNotEmpty)
                section(
                  _buildSectionLayout(
                    title: 'video'.tr(),
                    icon: Iconsax.video_play,
                    child: _VideoFrame(
                      child: HallVideoPlayer(
                        videoUrl: branch.videoUrl!,
                        coverUrl: _branchVideoCoverUrl(branch),
                        showHeader: false,
                      ),
                    ),
                  ),
                ),

              if (branch.hasEventBookings &&
                  branch.hallVideoUrl != null &&
                  branch.hallVideoUrl!.isNotEmpty &&
                  branch.hallVideoUrl != branch.videoUrl)
                section(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: _VideoFrame(
                      child: HallVideoPlayer(
                        videoUrl: branch.hallVideoUrl!,
                        coverUrl: _hallVideoCoverUrl(branch),
                        showHeader: false,
                      ),
                    ),
                  ),
                ),

              if (branch.hasEventBookings || branch.hasSchoolTrips)
                section(_buildBookingOptionsSection(context, branch)),

              if (branch.offers != null && branch.offers!.isNotEmpty)
                section(
                  _buildSectionLayout(
                    title: 'offers'.tr(),
                    icon: Iconsax.discount_shape,
                    child: OffersSection(offers: branch.offers!),
                    padding: EdgeInsets.zero,
                  ),
                ),

              // Subscription plans & catalog offer products (API)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BranchCommerceSection(branchId: branch.id),
              ),

              if (branch.images != null && branch.images!.isNotEmpty)
                section(
                  _buildSectionLayout(
                    title: 'gallery'.tr(),
                    icon: Iconsax.gallery,
                    padding: EdgeInsets.zero,
                    child: GalleryCarouselWidget(images: branch.images),
                  ),
                ),

              if (branch.amenities != null && branch.amenities!.isNotEmpty)
                section(
                  _buildSectionLayout(
                    title: 'amenities'.tr(),
                    icon: Iconsax.star,
                    child: _buildAmenities(branch.amenities!),
                  ),
                ),

              section(_buildBranchWorkingHoursSection(branch)),

              if (hasPhone || hasWhatsapp)
                section(
                  _buildBranchContactSection(branch, hasPhone, hasWhatsapp),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, BranchEntity branch) {
    final imageUrl = resolveFileUrl(
      branch.coverImage ??
          ((branch.images != null && branch.images!.isNotEmpty)
              ? branch.images!.first
              : null),
    );
    final top = MediaQuery.paddingOf(context).top;
    final isOpen = branch.status == 'active';
    const expanded = 380.0;

    return SliverAppBar(
      expandedHeight: expanded,
      pinned: true,
      stretch: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: _ember.last,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: Center(
        child: _CircleButton(
          icon: Icons.arrow_back_rounded,
          onTap: () => Navigator.of(context).pop(),
        ),
      ),
      actions: [
        _CircleButton(
          icon: Iconsax.notification,
          onTap: () => Navigator.pushNamed(context, AppRoutes.notifications),
        ),
        const SizedBox(width: 12),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final minH = kToolbarHeight + top + 28;
          // 1 when fully expanded, 0 once collapsed into the toolbar.
          final t = ((constraints.maxHeight - minH) / (expanded + top - minH)).clamp(
            0.0,
            1.0,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'branch_${branch.id}',
                child: imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) =>
                            Container(color: const Color(0xFFFFD9B3)),
                        errorWidget: (_, _, _) => const _EmberFill(),
                      )
                    : const _EmberFill(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.35, 1],
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.85),
                    ],
                  ),
                ),
              ),
              // Ember wash that takes over as the header collapses.
              Opacity(
                opacity: 1 - t,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: _ember),
                  ),
                ),
              ),
              if (t < 0.25)
                Positioned(
                  top: top,
                  height: kToolbarHeight,
                  left: 72,
                  right: 72,
                  child: Center(
                    child: Opacity(
                      opacity: 1 - t * 4,
                      child: Text(
                        _displayName(branch),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 50,
                child: Opacity(
                  opacity: t,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                            children: [
                              _HeaderPill(
                                color: isOpen
                                    ? _green
                                    : const Color(0xFFEF4444),
                                label: isOpen ? 'open'.tr() : 'closed'.tr(),
                                pulse: true,
                              ),
                              if (branch.isDecorated == true) ...[
                                const SizedBox(width: 8),
                                _HeaderPill(
                                  color: const Color(0xFF7C4DFF),
                                  label: 'decorated'.tr(),
                                ),
                              ],
                            ],
                          )
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .slideX(begin: 0.2, end: 0),
                      const SizedBox(height: 10),
                      Text(
                            _displayName(branch),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.15,
                              shadows: [
                                Shadow(
                                  color: Color(0x66000000),
                                  offset: Offset(0, 3),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          )
                          .animate()
                          .fadeIn(duration: 450.ms)
                          .slideY(
                            begin: 0.3,
                            end: 0,
                            curve: Curves.easeOutBack,
                          ),
                      if (branch.location.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Iconsax.location5, size: 15, color: _sun),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                branch.location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ).animate().fadeIn(delay: 300.ms),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(28),
        child: Container(
          height: 28,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: kPlayfulCream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: _peach,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }

  /// Rating, today's hours and directions in one sticker card.
  Widget _buildQuickFacts(BranchEntity branch) {
    final today = _today(branch);
    final hasRating = branch.rating != null && branch.rating! > 0;

    return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _peach, width: 2),
              boxShadow: [
                BoxShadow(
                  color: _ember.first.withValues(alpha: 0.2),
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _FactTile(
                      icon: Iconsax.star1,
                      color: _sun,
                      value: hasRating
                          ? branch.rating!.toStringAsFixed(1)
                          : '—',
                      label: hasRating && (branch.reviewsCount ?? 0) > 0
                          ? '${branch.reviewsCount} ${'reviews'.tr()}'
                          : 'rating'.tr(),
                    ),
                  ),
                  const _FactDivider(),
                  Expanded(
                    child: _FactTile(
                      icon: Iconsax.clock5,
                      color: today == null || today.closed
                          ? const Color(0xFFEF4444)
                          : _green,
                      value: today?.label ?? '—',
                      label: today?.open == true
                          ? 'open_now'.tr()
                          : 'today'.tr(),
                      pulse: today?.open == true,
                    ),
                  ),
                  const _FactDivider(),
                  Expanded(
                    child: _FactTile(
                      icon: Iconsax.location5,
                      color: _ember.last,
                      value: 'map'.tr(),
                      label: 'location'.tr(),
                      onTap: () => _openMap(branch),
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .animate()
        .fadeIn(duration: 400.ms)
        .scaleXY(
          begin: 0.9,
          end: 1,
          curve: Curves.easeOutBack,
          duration: 500.ms,
        );
  }

  Widget _buildAbout(String description) {
    final long = description.length > 180;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Text(
              description,
              maxLines: long && !_isAboutExpanded ? 4 : null,
              overflow: long && !_isAboutExpanded
                  ? TextOverflow.ellipsis
                  : TextOverflow.visible,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.75,
                color: _brown,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (long) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => setState(() => _isAboutExpanded = !_isAboutExpanded),
              child: Text(
                _isAboutExpanded ? 'show_less'.tr() : 'read_more'.tr(),
                style: TextStyle(
                  color: _ember.last,
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAmenities(List<String> amenities) {
    const palette = [
      Color(0xFFFF8A00),
      Color(0xFF7C4DFF),
      Color(0xFF00B894),
      Color(0xFFFF4D8D),
      Color(0xFF2E86FF),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < amenities.length; i++)
          Builder(
            builder: (context) {
              final c = palette[i % palette.length];
              return Container(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 14, 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: c.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.withValues(alpha: 0.18),
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      amenities[i],
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ).animate().scaleXY(
                begin: 0.6,
                end: 1,
                delay: (50 * i).ms,
                duration: 450.ms,
                curve: Curves.elasticOut,
              );
            },
          ),
      ],
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: _peach, width: 2),
    boxShadow: [
      BoxShadow(
        color: _ember.first.withValues(alpha: 0.14),
        offset: const Offset(0, 5),
      ),
    ],
  );

  Widget _buildSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _ember,
                ),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLayout({
    required String title,
    required IconData icon,
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(title, icon),
        const SizedBox(height: 14),
        Padding(
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 20),
          child: child,
        ),
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildBranchWorkingHoursSection(BranchEntity branch) {
    return _buildSectionLayout(
      title: 'working_hours'.tr(),
      icon: Iconsax.clock,
      child: _buildWorkingHoursContent(branch),
    );
  }

  Widget _buildWorkingHoursContent(BranchEntity branch) {
    if (branch.workingHours == null || branch.workingHours!.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            Icon(Iconsax.calendar_tick, size: 24, color: _ember.first),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'working_hours_all_week'.tr(),
                style: const TextStyle(
                  fontSize: 14.5,
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final sortedEntries = _sortWorkingHoursByToday(branch.workingHours!);
    final todayEntry = sortedEntries.first;
    final otherEntries = sortedEntries.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTodayCard(todayEntry.key, todayEntry.value),
        if (otherEntries.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            decoration: _cardDecoration(),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _isWorkingHoursExpanded
                      ? Column(
                          children: [
                            for (var i = 0; i < otherEntries.length; i++)
                              _buildDayRow(
                                otherEntries[i].key,
                                otherEntries[i].value,
                                i.isOdd,
                              ),
                          ],
                        )
                      : const SizedBox(width: double.infinity),
                ),
                InkWell(
                  onTap: () => setState(
                    () => _isWorkingHoursExpanded = !_isWorkingHoursExpanded,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isWorkingHoursExpanded
                              ? 'hide_other_days'.tr()
                              : 'show_other_days'.tr(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _ember.last,
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: _isWorkingHoursExpanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 300),
                          child: Icon(
                            Iconsax.arrow_down_1,
                            size: 18,
                            color: _ember.last,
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
      ],
    );
  }

  Widget _buildTodayCard(String dayName, dynamic hours) {
    final raw = _formatWorkingHours(hours);
    final isClosed = raw == 'closed'.tr();
    final isOpenNow = !isClosed && _isCurrentlyOpen(raw);
    final display = isClosed ? raw : _convertTo12HourRange(raw);
    final colors = isClosed
        ? const [Color(0xFFFF6B6B), Color(0xFFD63031)]
        : _ember;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.35),
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isClosed ? Iconsax.lock_1 : Iconsax.clock5,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _translateDayName(dayName),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _sun,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'today'.tr(),
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  display,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          if (isOpenNow)
            Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'open_now'.tr(),
                        style: const TextStyle(
                          color: _green,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scaleXY(begin: 1, end: 1.06, duration: 800.ms),
        ],
      ),
    );
  }

  Widget _buildDayRow(String dayName, dynamic hours, bool shaded) {
    final raw = _formatWorkingHours(hours);
    final isClosed = raw == 'closed'.tr();
    final display = isClosed ? raw : _convertTo12HourRange(raw);
    return Container(
      color: shaded ? const Color(0xFFFFF8F0) : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isClosed ? const Color(0xFFEF4444) : _peach,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _translateDayName(dayName),
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
          Text(
            display,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isClosed ? const Color(0xFFEF4444) : _brown,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBranchContactSection(
    BranchEntity branch,
    bool hasPhone,
    bool hasWhatsapp,
  ) {
    return _buildSectionLayout(
      title: 'contact_info'.tr(),
      icon: Iconsax.call,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            if (hasPhone)
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _ember.first.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Iconsax.call5, color: _ember.last, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'phone_number'.tr(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _brown,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            branch.contactPhone!,
                            style: const TextStyle(
                              fontSize: 18,
                              color: _ink,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            if (hasPhone) const SizedBox(height: 14),
            Row(
              children: [
                if (hasPhone)
                  Expanded(
                    child: _GradientButton(
                      label: 'call_now'.tr(),
                      icon: const Icon(
                        Iconsax.call5,
                        color: Colors.white,
                        size: 19,
                      ),
                      onTap: () => _call(branch),
                    ),
                  ),
                if (hasPhone && hasWhatsapp) const SizedBox(width: 10),
                if (hasWhatsapp)
                  hasPhone
                      ? _SquareIconButton(
                          icon: const FaIcon(
                            FontAwesomeIcons.whatsapp,
                            color: Colors.white,
                            size: 20,
                          ),
                          color: const Color(0xFF25D366),
                          onTap: () => _whatsapp(branch),
                        )
                      : Expanded(
                          child: _GradientButton(
                            label: 'contact_info'.tr(),
                            icon: const FaIcon(
                              FontAwesomeIcons.whatsapp,
                              color: Colors.white,
                              size: 20,
                            ),
                            colors: const [
                              Color(0xFF25D366),
                              Color(0xFF128C7E),
                            ],
                            onTap: () => _whatsapp(branch),
                          ),
                        ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingOptionsSection(
    BuildContext context,
    BranchEntity branch,
  ) {
    return _buildSectionLayout(
      title: 'booking_options'.tr(),
      icon: Iconsax.calendar_tick,
      child: Column(
        children: [
          if (branch.hasEventBookings)
            _BookingOptionCard(
              icon: Iconsax.cake,
              branchId: widget.branchId,
              productType: 'event',
              title: 'book_special_events'.tr(),
              description: 'special_events_description'.tr(),
              colors: const [Color(0xFFFF5CAB), Color(0xFFFF6A00)],
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.specialEventsCreate,
                arguments: {'branchId': widget.branchId},
              ),
            ),
          if (branch.hasEventBookings && branch.hasSchoolTrips)
            const SizedBox(height: 14),
          if (branch.hasSchoolTrips)
            _BookingOptionCard(
              icon: Iconsax.bus,
              branchId: widget.branchId,
              productType: 'trip',
              title: 'book_school_trips'.tr(),
              description: 'school_trips_description'.tr(),
              colors: const [Color(0xFF4C83FF), Color(0xFF7C4DFF)],
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.schoolTripsCreate,
                arguments: {'branchId': widget.branchId},
              ),
            ),
        ],
      ),
    );
  }

  List<MapEntry<String, dynamic>> _sortWorkingHoursByToday(
    Map<String, dynamic> workingHours,
  ) {
    final entries = workingHours.entries.toList();

    // Find today's entry
    final todayEntry = entries.firstWhere(
      (entry) => _isToday(entry.key),
      orElse: () => entries.first,
    );

    // Remove today from the list
    entries.remove(todayEntry);

    // Sort remaining entries by day order
    entries.sort((a, b) {
      final dayOrder = {
        'monday': 1,
        'tuesday': 2,
        'wednesday': 3,
        'thursday': 4,
        'friday': 5,
        'saturday': 6,
        'sunday': 7,
        'Monday': 1,
        'Tuesday': 2,
        'Wednesday': 3,
        'Thursday': 4,
        'Friday': 5,
        'Saturday': 6,
        'Sunday': 7,
        'الاثنين': 1,
        'الثلاثاء': 2,
        'الأربعاء': 3,
        'الخميس': 4,
        'الجمعة': 5,
        'السبت': 6,
        'الأحد': 7,
      };

      final aOrder = dayOrder[a.key.toLowerCase()] ?? 0;
      final bOrder = dayOrder[b.key.toLowerCase()] ?? 0;

      return aOrder.compareTo(bOrder);
    });

    return [todayEntry, ...entries];
  }

  bool _isToday(String dayName) {
    final now = DateTime.now();
    final today = now.weekday;

    final dayMap = {
      'monday': 1,
      'tuesday': 2,
      'wednesday': 3,
      'thursday': 4,
      'friday': 5,
      'saturday': 6,
      'sunday': 7,
      'Monday': 1,
      'Tuesday': 2,
      'Wednesday': 3,
      'Thursday': 4,
      'Friday': 5,
      'Saturday': 6,
      'Sunday': 7,
      'الاثنين': 1,
      'الثلاثاء': 2,
      'الأربعاء': 3,
      'الخميس': 4,
      'الجمعة': 5,
      'السبت': 6,
      'الأحد': 7,
    };

    return dayMap[dayName.toLowerCase()] == today;
  }

  String _translateDayName(String dayName) {
    final dayTranslations = {
      'monday': 'monday'.tr(),
      'tuesday': 'tuesday'.tr(),
      'wednesday': 'wednesday'.tr(),
      'thursday': 'thursday'.tr(),
      'friday': 'friday'.tr(),
      'saturday': 'saturday'.tr(),
      'sunday': 'sunday'.tr(),
      'Monday': 'monday'.tr(),
      'Tuesday': 'tuesday'.tr(),
      'Wednesday': 'wednesday'.tr(),
      'Thursday': 'thursday'.tr(),
      'Friday': 'friday'.tr(),
      'Saturday': 'saturday'.tr(),
      'Sunday': 'sunday'.tr(),
    };

    return dayTranslations[dayName] ?? dayName;
  }

  bool _isCurrentlyOpen(String hours) {
    try {
      final timePattern = RegExp(r'(\d{1,2}):(\d{2})');
      final matches = timePattern.allMatches(hours).toList();

      if (matches.length >= 2) {
        final now = DateTime.now();
        final currentTimeInMinutes = now.hour * 60 + now.minute;

        final openTimeInMinutes =
            int.parse(matches[0].group(1)!) * 60 +
            int.parse(matches[0].group(2)!);
        final closeTimeInMinutes =
            int.parse(matches[1].group(1)!) * 60 +
            int.parse(matches[1].group(2)!);

        return currentTimeInMinutes >= openTimeInMinutes &&
            currentTimeInMinutes <= closeTimeInMinutes;
      }
    } catch (e) {
      // Ignore parse failure
    }
    return false;
  }

  String _formatWorkingHours(dynamic hours) {
    if (hours == null) return 'closed'.tr();

    if (hours is Map) {
      if (hours.containsKey('closed') && hours['closed'] == true) {
        return 'closed'.tr();
      }
      if (hours.containsKey('open') && hours.containsKey('close')) {
        final openTime = hours['open']?.toString() ?? '';
        final closeTime = hours['close']?.toString() ?? '';
        if (openTime.isNotEmpty && closeTime.isNotEmpty) {
          return '$openTime - $closeTime';
        }
      }
      hours = hours.toString();
    }

    String cleanHours = hours.toString().trim();

    if (cleanHours.contains('closed') || cleanHours.contains('closed: true')) {
      return 'closed'.tr();
    }

    if (cleanHours.contains('open:') && cleanHours.contains('close:')) {
      final openMatch = RegExp(
        r'open:\s*(\d{1,2}:\d{2})',
      ).firstMatch(cleanHours);
      final closeMatch = RegExp(
        r'close:\s*(\d{1,2}:\d{2})',
      ).firstMatch(cleanHours);
      if (openMatch != null && closeMatch != null) {
        return '${openMatch.group(1)} - ${closeMatch.group(1)}';
      }
    }

    if (cleanHours.contains(' - ') || cleanHours.contains('-')) {
      return cleanHours.replaceAll('-', ' - ');
    }

    final timePattern = RegExp(r'(\d{1,2}:\d{2})');
    final matches = timePattern.allMatches(cleanHours).toList();

    if (matches.length >= 2) {
      return '${matches[0].group(1)} - ${matches[1].group(1)}';
    }
    if (matches.length == 1) {
      return '${matches[0].group(1)} - ${matches[0].group(1)}';
    }

    if (cleanHours.toLowerCase() == 'true') return '24/7';
    if (cleanHours.toLowerCase() == 'false' || cleanHours.isEmpty) {
      return 'closed'.tr();
    }

    if (RegExp(r'^\d+$').hasMatch(cleanHours)) {
      final num = int.tryParse(cleanHours);
      if (num == 0) return 'closed'.tr();
      if (num == 1) return '24/7';
    }

    if (cleanHours.toLowerCase() == 'null' ||
        cleanHours.toLowerCase() == 'undefined') {
      return 'closed'.tr();
    }

    return cleanHours;
  }

  String _convertTo12Hour(String time) {
    try {
      final parts = time.split(':');
      if (parts.length != 2) return time;
      int hour = int.parse(parts[0]);
      final minute = parts[1];
      final period = hour >= 12 ? 'pm'.tr() : 'am'.tr();
      hour = hour % 12;
      if (hour == 0) hour = 12;
      return '$hour:$minute $period';
    } catch (e) {
      return time;
    }
  }

  String _convertTo12HourRange(String range) {
    if (range == '24/7' || range == 'closed'.tr()) return range;
    try {
      final parts = range.split(' - ');
      if (parts.length != 2) return range;
      return '${_convertTo12Hour(parts[0])} - ${_convertTo12Hour(parts[1])}';
    } catch (e) {
      return range;
    }
  }
}

class _EmberFill extends StatelessWidget {
  const _EmberFill();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _ember,
        ),
      ),
      child: Icon(
        Iconsax.building_4,
        color: Colors.white.withValues(alpha: 0.4),
        size: 64,
      ),
    );
  }
}

/// Frosted round button for the header; [light] gives a solid white one for
/// pages without a photo behind.
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    this.light = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: light ? Colors.white : Colors.white.withValues(alpha: 0.22),
        border: Border.all(
          color: light ? _peach : Colors.white.withValues(alpha: 0.35),
        ),
      ),
      child: Icon(icon, color: light ? _ink : Colors.white, size: 20),
    );
    return GestureDetector(
      onTap: onTap,
      child: light
          ? button
          : ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: button,
              ),
            ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.color,
    required this.label,
    this.pulse = false,
  });

  final Color color;
  final String label;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          pulse
              ? dot
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .fade(begin: 0.3, end: 1, duration: 800.ms)
              : dot,
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    this.onTap,
    this.pulse = false,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback? onTap;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 20),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          pulse
              ? badge
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scaleXY(begin: 1, end: 1.1, duration: 700.ms)
              : badge,
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: onTap != null ? _ember.last : _ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}

class _FactDivider extends StatelessWidget {
  const _FactDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1.5,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}

class _VideoFrame extends StatelessWidget {
  const _VideoFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF8A00), Color(0xFFFFC23D), Color(0xFFE10000)],
        ),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(23), child: child),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.colors = _ember,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return _Squish(
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: 0.35),
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final Widget icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Squish(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Center(child: icon),
      ),
    );
  }
}

class _BookingOptionCard extends StatelessWidget {
  const _BookingOptionCard({
    required this.icon,
    required this.branchId,
    required this.productType,
    required this.title,
    required this.description,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String branchId;

  /// `event|trip`: which automatic discount the card advertises.
  final String productType;
  final String title;
  final String description;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Squish(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: 0.35),
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Decorative bubbles.
            PositionedDirectional(
              end: -30,
              top: -30,
              child: _Bubble(size: 110),
            ),
            PositionedDirectional(
              end: 60,
              bottom: -26,
              child: _Bubble(size: 60),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(icon, color: colors.first, size: 30),
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: -0.03, end: 0.03, duration: 1200.ms),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.white.withValues(alpha: 0.88),
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                        // The price is only known after the form, so the card
                        // shows the discount itself.
                        ApplicableCouponBuilder(
                          branchId: branchId,
                          productType: productType,
                          builder: (context, coupon) => coupon == null
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: DiscountBadge(coupon: coupon),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                    // Material arrows mirror themselves in RTL.
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 20,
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
        color: Colors.white.withValues(alpha: 0.14),
      ),
    );
  }
}

/// Squishes down while pressed.
class _Squish extends StatefulWidget {
  const _Squish({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Squish> createState() => _SquishState();
}

class _SquishState extends State<_Squish> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
