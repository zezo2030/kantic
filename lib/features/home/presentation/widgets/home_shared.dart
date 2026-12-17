import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:iconsax/iconsax.dart';
import 'package:url_launcher/url_launcher.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../pages/branches_with_offers_page.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/featured_offers_section.dart';
import '../widgets/nearby_branches_section.dart';
import '../widgets/activity_carousel.dart';
import '../widgets/organizing_branch_carousel.dart';
import '../widgets/home_intro_video_banner.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../notifications/presentation/cubit/notifications_cubit.dart';
import '../../../main/presentation/cubit/main_navigation_cubit.dart';
import '../../../events/presentation/pages/my_event_requests_page.dart';
import '../../../branches/presentation/cubit/branches_cubit.dart';
import '../../../branches/presentation/cubit/branches_state.dart';
import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/utils/url_utils.dart';

/// One of the three booking entry points shown in every home header.
class HomeQuickAction {
  const HomeQuickAction({
    required this.labelKey,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final String labelKey;
  final IconData icon;
  final List<Color> colors;
  final void Function(BuildContext context) onTap;

  static final all = <HomeQuickAction>[
    HomeQuickAction(
      labelKey: 'book_tickets',
      icon: Iconsax.ticket,
      colors: const [Color(0xFFFF8A00), Color(0xFFFF3D00)],
      onTap: (context) {
        try {
          context.read<MainNavigationCubit>().changeTab(1);
        } catch (_) {}
      },
    ),
    HomeQuickAction(
      labelKey: 'school_trips',
      icon: Iconsax.bus,
      colors: const [Color(0xFFFF5E00), Color(0xFFE10000)],
      onTap: (context) => Navigator.pushNamed(context, AppRoutes.schoolTrips),
    ),
    HomeQuickAction(
      labelKey: 'private_events',
      icon: Iconsax.cake,
      colors: const [Color(0xFFE10000), Color(0xFF8E0000)],
      onTap: (context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MyEventRequestsPage()),
      ),
    ),
  ];
}

/// A home section's content, with the metadata each design needs to draw
/// its own header. [hasOwnHeader] sections already render a title.
class HomeSectionSpec {
  const HomeSectionSpec({
    required this.id,
    required this.child,
    this.titleKey,
    this.subtitleKey,
    this.icon,
    this.trailing,
  });

  final String id;
  final Widget child;
  final String? titleKey;
  final String? subtitleKey;
  final IconData? icon;
  final Widget? trailing;

  bool get hasOwnHeader => titleKey == null;
}

List<HomeSectionSpec> buildHomeSections(
  BuildContext context,
  HomeLoaded state, {
  Widget Function(VoidCallback onTap)? whatsappButtonBuilder,
  Widget Function(int activityCount)? activitiesBannerBuilder,
}) {
  final data = state.data;
  final intro = data.introVideo;
  final whatsappPhone = resolveOrganizingWhatsappPhone(state);

  return [
    if (intro != null && intro.videoUrl.isNotEmpty)
      HomeSectionSpec(
        id: 'intro',
        child: HomeIntroVideoBanner(
          videoUrl: resolveFileUrl(intro.videoUrl),
          coverUrl:
              intro.videoCoverUrl != null && intro.videoCoverUrl!.isNotEmpty
              ? resolveFileUrl(intro.videoCoverUrl!)
              : null,
        ),
      ),
    if (data.banners.isNotEmpty)
      HomeSectionSpec(
        id: 'banners',
        titleKey: 'latest_updates',
        subtitleKey: 'discover_whats_new',
        icon: Iconsax.flash_1,
        child: BannerCarousel(banners: data.banners),
      ),
    if (data.offers.isNotEmpty)
      HomeSectionSpec(
        id: 'offers',
        child: FeaturedOffersSection(
          offers: data.offers,
          featuredBranches: data.featuredBranches,
          onViewAll: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BranchesWithOffersPage(
                offers: data.offers,
                featuredBranches: data.featuredBranches,
              ),
            ),
          ),
        ),
      ),
    // «فعالياتنا» banner that introduces the activities section.
    if (data.activities.isNotEmpty && activitiesBannerBuilder != null)
      HomeSectionSpec(
        id: 'activities_banner',
        child: activitiesBannerBuilder(data.activities.length),
      ),
    if (data.activities.isNotEmpty)
      HomeSectionSpec(
        id: 'activities',
        titleKey: 'our_activities',
        subtitleKey: 'join_our_events',
        icon: Iconsax.star_1,
        child: ActivityCarousel(activities: data.activities),
      ),
    HomeSectionSpec(
      id: 'nearby',
      child: BlocBuilder<BranchesCubit, BranchesState>(
        builder: (context, branchesState) {
          final source = branchesState.branches.isNotEmpty
              ? branchesState.branches
              : data.featuredBranches;
          if (source.isEmpty) return const SizedBox.shrink();
          return NearbyBranchesSection(
            branches: source,
            onViewAll: () {
              try {
                context.read<MainNavigationCubit>().changeTab(1);
              } catch (_) {}
            },
          );
        },
      ),
    ),
    if (data.organizingBranches.isNotEmpty)
      HomeSectionSpec(
        id: 'organizing',
        titleKey: 'organizing_branches',
        subtitleKey: 'discover_organizers',
        icon: Iconsax.building_4,
        trailing: whatsappPhone != null && whatsappButtonBuilder != null
            ? whatsappButtonBuilder(
                () => openOrganizingBranchWhatsApp(context, whatsappPhone),
              )
            : null,
        child: OrganizingBranchCarousel(
          organizingBranches: data.organizingBranches,
        ),
      ),
  ];
}

bool isHomeEmpty(HomeLoaded state) =>
    state.data.banners.isEmpty &&
    state.data.offers.isEmpty &&
    state.data.featuredBranches.isEmpty;

String? resolveOrganizingWhatsappPhone(HomeLoaded state) {
  final globalPhone = state.data.organizingBranchesWhatsappPhone?.trim();
  if (globalPhone != null && globalPhone.isNotEmpty) return globalPhone;
  for (final branch in state.data.organizingBranches) {
    final branchPhone = branch.whatsappPhone?.trim();
    if (branchPhone != null && branchPhone.isNotEmpty) return branchPhone;
  }
  return null;
}

String? normalizeWhatsAppNumber(String? raw) {
  if (raw == null) return null;
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  return digits.isEmpty ? null : digits;
}

Future<void> openOrganizingBranchWhatsApp(
  BuildContext context,
  String? phone,
) async {
  final whatsappNumber = normalizeWhatsAppNumber(phone);
  if (whatsappNumber == null) return;

  final message = Uri.encodeComponent(
    context.locale.languageCode == 'ar'
        ? 'مرحباً، أريد الاستفسار عن خدمات الفرع المنظم'
        : 'Hello, I would like to ask about organizing branch services.',
  );
  final uri = Uri.parse('https://wa.me/$whatsappNumber?text=$message');

  try {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('cannot_open_whatsapp'.tr())));
    }
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('error_occurred'.tr())));
  }
}

/// Time-of-day greeting key, e.g. «صباح الخير».
String greetingKey() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'good_morning';
  if (hour < 18) return 'good_afternoon';
  return 'good_evening';
}

String formatPoints(int points) {
  if (points < 1000) return '$points';
  if (points < 1000000) {
    final k = points / 1000.0;
    return k % 1 == 0 ? '${k.toInt()}K' : '${k.toStringAsFixed(1)}K';
  }
  final m = points / 1000000.0;
  return m % 1 == 0 ? '${m.toInt()}M' : '${m.toStringAsFixed(1)}M';
}

/// Rebuilds with the signed-in user's first name and loyalty points.
class HomeUserBuilder extends StatelessWidget {
  const HomeUserBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, String? firstName, int points)
  builder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        if (authState is! Authenticated) return builder(context, null, 0);
        final name = authState.user.name.trim();
        final firstName = name.isEmpty
            ? null
            : name.split(RegExp(r'\s+')).first;
        return builder(
          context,
          firstName,
          authState.user.wallet?.loyaltyPoints ?? 0,
        );
      },
    );
  }
}

/// Rebuilds with the unread notification count.
class HomeUnreadBuilder extends StatelessWidget {
  const HomeUnreadBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, int unread) builder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) => builder(
        context,
        state is NotificationsLoaded ? state.unreadCount : 0,
      ),
    );
  }
}

void openLoyalty(BuildContext context) {
  if (context.read<AuthCubit>().state is! Authenticated) return;
  Navigator.pushNamed(context, AppRoutes.loyalty);
}

void openNotifications(BuildContext context) =>
    Navigator.pushNamed(context, '/notifications');

Future<void> refreshHome(BuildContext context) =>
    context.read<HomeCubit>().refreshHomeData();

/// Scales down while pressed — shared tactile feedback for the new designs.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.94,
  });

  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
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
        scale: _pressed ? widget.pressedScale : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
