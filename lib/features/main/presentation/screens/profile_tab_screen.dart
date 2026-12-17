import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:iconsax/iconsax.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../auth/presentation/screens/edit_profile_screen.dart';
import '../../../wallet/presentation/screens/wallet_screen.dart';
import '../../../wallet/presentation/cubit/wallet_cubit.dart';
import '../../../loyalty/presentation/screens/loyalty_screen.dart';
import '../../../events/presentation/pages/my_event_requests_page.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/routes/app_route_generator.dart';
import '../../../../core/utils/wallet_amount_format.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import '../../../auth/domain/entities/user_entity.dart';
import 'package:get_it/get_it.dart';

class ProfileTabScreen extends StatelessWidget {
  const ProfileTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is Unauthenticated) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/welcome',
            (route) => false,
          );
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        } else if (state is ProfileUpdated) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('profile_updated_successfully'.tr()),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is ProfileUpdateError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        } else if (state is LanguageUpdated) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('language_updated_successfully'.tr()),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is LanguageUpdateError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        } else if (state is AccountDeleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('account_deleted'.tr()),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is AccountDeleteError) {
          // Show error dialog for better visibility
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showDeleteAccountErrorDialog(context, state.message);
          });
        }
      },
      builder: (context, state) {
        // Check if user is guest
        if (state is Guest) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushNamed(context, '/login');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('login_required'.tr()),
                backgroundColor: Colors.orange,
              ),
            );
          });
          return const Center(child: CircularProgressIndicator());
        }

        if (state is AuthLoading ||
            state is ProfileUpdating ||
            state is AccountDeleting) {
          return const Center(child: CircularProgressIndicator());
        } else if (state is Authenticated) {
          return _buildProfileContent(context, state.user);
        } else {
          return _buildErrorContent(context);
        }
      },
    );
  }

  Widget _buildProfileContent(BuildContext context, UserEntity user) {
    return _PlayfulProfileView(user: user, screen: this);
  }

  Widget _buildErrorContent(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            'error_loading_profile'.tr(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              context.read<AuthCubit>().getProfile();
            },
            child: Text('retry'.tr()),
          ),
        ],
      ),
    );
  }

  void _openLoyaltyScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoyaltyScreen()),
    ).then((_) {
      if (context.mounted) context.read<AuthCubit>().refreshProfileSilent();
    });
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('logout'.tr()),
        content: Text('logout_confirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<AuthCubit>().logout();
            },
            child: Text('logout'.tr()),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('select_language'.tr()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('language_arabic'.tr()),
              leading: const Icon(Iconsax.flag),
              onTap: () async {
                Navigator.pop(dialogContext);
                if (context.locale.languageCode == 'ar') return;
                await context.setLocale(const Locale('ar'));
                if (!context.mounted) return;
                context.read<AuthCubit>().updateLanguage('ar');
              },
            ),
            ListTile(
              title: Text('language_english'.tr()),
              leading: const Icon(Iconsax.flag),
              onTap: () async {
                Navigator.pop(dialogContext);
                if (context.locale.languageCode == 'en') return;
                await context.setLocale(const Locale('en'));
                if (!context.mounted) return;
                context.read<AuthCubit>().updateLanguage('en');
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final url = Uri.parse('https://privacy-sepia-three.vercel.app/');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('cannot_open_link'.tr()),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('error_opening_link'.tr()),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('delete_account'.tr()),
        content: Text('delete_account_confirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<AuthCubit>().deleteAccount();
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text('delete_account'.tr()),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountErrorDialog(BuildContext context, String errorKey) {
    // Check if dialog is already showing to avoid multiple dialogs
    if (!context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
              size: 24,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'delete_account_error'.tr(),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
        content: Text(
          errorKey.tr(),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
        ],
      ),
    );
  }

  void _showInviteFriendsDialog(BuildContext context) {
    const appLink =
        'https://play.google.com/store/apps/details?id=com.company.kinetic';
    final shareText = '${'try_kinetic_app'.tr()}\n\n$appLink';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primaryRed, AppColors.primaryPink],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Iconsax.share,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'share_app'.tr(),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 22,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'choose_share_platform'.tr(),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppColors.luxuryTextSecondary,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Iconsax.close_circle),
                      onPressed: () => Navigator.pop(context),
                      color: AppColors.luxuryTextSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Share Options Grid
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.85,
                  children: [
                    _buildShareAppIcon(
                      context,
                      iconWidget: const FaIcon(
                        FontAwesomeIcons.whatsapp,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'WhatsApp',
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        final uri = Uri.parse(
                          'https://wa.me/?text=${Uri.encodeComponent(shareText)}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('cannot_open_whatsapp'.tr()),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    _buildShareAppIcon(
                      context,
                      iconWidget: const FaIcon(
                        FontAwesomeIcons.facebookMessenger,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'Messenger',
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        final uri = Uri.parse(
                          'https://m.me/share?text=${Uri.encodeComponent(shareText)}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('cannot_open_messenger'.tr()),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    _buildShareAppIcon(
                      context,
                      iconWidget: const FaIcon(
                        FontAwesomeIcons.facebook,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'Facebook',
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        final uri = Uri.parse(
                          'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(appLink)}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('cannot_open_facebook'.tr()),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    _buildShareAppIcon(
                      context,
                      iconWidget: const FaIcon(
                        FontAwesomeIcons.xTwitter,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'X',
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        final uri = Uri.parse(
                          'https://twitter.com/intent/tweet?text=${Uri.encodeComponent(shareText)}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('cannot_open_x'.tr())),
                            );
                          }
                        }
                      },
                    ),
                    _buildShareAppIcon(
                      context,
                      iconWidget: const FaIcon(
                        FontAwesomeIcons.telegram,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'Telegram',
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        final uri = Uri.parse(
                          'https://t.me/share/url?url=${Uri.encodeComponent(appLink)}&text=${Uri.encodeComponent('try_kinetic_app'.tr())}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('cannot_open_telegram'.tr()),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    _buildShareAppIcon(
                      context,
                      iconWidget: const Icon(
                        Iconsax.share,
                        size: 28,
                        color: Colors.white,
                      ),
                      title: 'other'.tr(),
                      color: AppColors.primaryRed,
                      onTap: () async {
                        Navigator.pop(context);
                        await Share.share(shareText);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShareAppIcon(
    BuildContext context, {
    required Widget iconWidget,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.primaryRed.withOpacity(0.1),
                AppColors.primaryPink.withOpacity(0.05),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.primaryRed.withOpacity(0.2),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryRed, AppColors.primaryPink],
                  ),
                  shape: BoxShape.circle,
                ),
                child: iconWidget,
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryRed,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class _PlayfulProfileView extends StatefulWidget {
  const _PlayfulProfileView({required this.user, required this.screen});

  final UserEntity user;
  final ProfileTabScreen screen;

  @override
  State<_PlayfulProfileView> createState() => _PlayfulProfileViewState();
}

class _PlayfulProfileViewState extends State<_PlayfulProfileView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sky = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  bool _scrolled = false;

  UserEntity get user => widget.user;
  ProfileTabScreen get screen => widget.screen;

  void _openWallet() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BlocProvider(
          create: (context) => GetIt.instance<WalletCubit>(),
          child: const WalletScreen(),
        ),
      ),
    ).then((_) {
      if (mounted) context.read<AuthCubit>().refreshProfileSilent();
    });
  }

  void _openEditProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    // Matches `MainScreen` floating bottom nav `Positioned.bottom`.
    final floatingNavBottomOffset = mediaQuery.padding.bottom > 0
        ? mediaQuery.padding.bottom + 8.0
        : 24.0;
    // Bottom nav pill height + small gap.
    const floatingNavBarHeight = 96.0;

    var i = 0;
    Widget enter(Widget child) {
      final delay = (70 * i++).ms;
      return child
          .animate()
          .fadeIn(delay: delay, duration: 350.ms)
          .slideY(begin: 0.08, delay: delay, curve: Curves.easeOutCubic);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _scrolled ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: _cream,
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            final scrolled = n.metrics.pixels > 200;
            if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
            return false;
          },
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: EdgeInsets.only(
                  bottom: 16 + floatingNavBottomOffset + floatingNavBarHeight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(mediaQuery.padding.top),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          enter(_buildStats()),
                          const SizedBox(height: 26),
                          enter(
                            _SectionTitle(
                              icon: Iconsax.ticket_star,
                              title: 'subscriptions_and_offers_profile'.tr(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          enter(_buildBookingsGrid()),
                          const SizedBox(height: 26),
                          enter(
                            _SectionTitle(
                              icon: Iconsax.user_octagon,
                              title: 'settings'.tr(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          enter(
                            _MenuGroup(
                              children: [
                                _MenuRow(
                                  icon: Iconsax.user_edit,
                                  color: const Color(0xFFFF6A00),
                                  title: 'edit_profile'.tr(),
                                  subtitle: 'edit_profile_subtitle'.tr(),
                                  onTap: _openEditProfile,
                                ),
                                _MenuRow(
                                  icon: Iconsax.language_square,
                                  color: const Color(0xFF4C83FF),
                                  title: 'change_language'.tr(),
                                  trailing: _ValuePill(
                                    context.locale.languageCode == 'ar'
                                        ? 'language_arabic'.tr()
                                        : 'language_english'.tr(),
                                  ),
                                  onTap: () =>
                                      screen._showLanguageDialog(context),
                                ),
                                _MenuRow(
                                  icon: Iconsax.star_1,
                                  color: const Color(0xFFE0A100),
                                  title: 'loyalty_program'.tr(),
                                  subtitle: 'loyalty_program_subtitle'.tr(),
                                  onTap: () =>
                                      screen._openLoyaltyScreen(context),
                                ),
                                _MenuRow(
                                  icon: Iconsax.gift,
                                  color: const Color(0xFFFF5CAB),
                                  title: 'referrals_title'.tr(),
                                  subtitle: 'referrals_menu_subtitle'.tr(),
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    AppRoutes.referrals,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          enter(_buildInviteCard()),
                          const SizedBox(height: 26),
                          enter(
                            _SectionTitle(
                              icon: Iconsax.message_question,
                              title: 'help_support'.tr(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          enter(
                            _MenuGroup(
                              children: [
                                _MenuRow(
                                  icon: Iconsax.headphone,
                                  color: const Color(0xFF14B8A6),
                                  title: 'help_support'.tr(),
                                  subtitle: 'support_help_subtitle'.tr(),
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    AppRoutes.support,
                                  ),
                                ),
                                _MenuRow(
                                  icon: Iconsax.shield_tick,
                                  color: const Color(0xFF7C4DFF),
                                  title: 'privacy_policy'.tr(),
                                  subtitle: 'privacy_policy_subtitle'.tr(),
                                  onTap: () =>
                                      screen._openPrivacyPolicy(context),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),
                          enter(_buildLogout()),
                          const SizedBox(height: 10),
                          Center(
                            child: TextButton.icon(
                              onPressed: () =>
                                  screen._showDeleteAccountDialog(context),
                              icon: const Icon(
                                Iconsax.trash,
                                size: 16,
                                color: AppColors.errorColor,
                              ),
                              label: Text(
                                'delete_account'.tr(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.errorColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Cream strip behind the status bar once the sky scrolls away.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _scrolled ? 1 : 0,
                    child: Container(
                      height: mediaQuery.padding.top,
                      color: _cream,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Wavy orange sky with the avatar, name and phone.
  Widget _buildHeader(double topInset) {
    final initial = user.name.trim().isNotEmpty
        ? user.name.trim()[0].toUpperCase()
        : 'U';
    return SizedBox(
      height: topInset + 250,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _sky,
              builder: (_, _) => CustomPaint(
                painter: PlayfulWavePainter(_sky.value),
                foregroundPainter: PlayfulConfettiPainter(_sky.value),
              ),
            ),
          ),
          PositionedDirectional(
            top: topInset + 10,
            end: 16,
            child: _GlassButton(icon: Iconsax.edit_2, onTap: _openEditProfile),
          ),
          Positioned(
            top: topInset + 18,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const SweepGradient(
                      colors: [_sun, Colors.white, Color(0xFFFFB3C7), _sun],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _ember.last.withValues(alpha: 0.4),
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: ShaderMask(
                      shaderCallback: (r) =>
                          const LinearGradient(colors: _ember).createShader(r),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ).animate().scaleXY(
                  begin: 0.6,
                  end: 1,
                  duration: 600.ms,
                  curve: Curves.elasticOut,
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    user.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (user.phone != null && user.phone!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Iconsax.call, color: Colors.white, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          user.phone!,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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
    );
  }

  Widget _buildStats() {
    final wallet = user.wallet;
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Iconsax.wallet_3,
            colors: const [Color(0xFF4C83FF), Color(0xFF7C4DFF)],
            label: 'my_wallet'.tr(),
            value: formatWalletMoney(wallet?.balance ?? 0, 'currency'.tr()),
            onTap: _openWallet,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Iconsax.star_1,
            colors: const [Color(0xFFFFB800), Color(0xFFFF8A00)],
            label: 'points'.tr(),
            value: '${wallet?.loyaltyPoints ?? 0}',
            onTap: () => screen._openLoyaltyScreen(context),
          ),
        ),
      ],
    );
  }

  Widget _buildBookingsGrid() {
    final items = [
      (
        icon: Iconsax.card,
        color: const Color(0xFFFF6A00),
        title: 'my_subscriptions'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.mySubscriptions),
      ),
      (
        icon: Iconsax.ticket,
        color: const Color(0xFFE10000),
        title: 'my_hall_tickets'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.myHallTickets),
      ),
      (
        icon: Iconsax.discount_shape,
        color: const Color(0xFFFF5CAB),
        title: 'my_offer_bookings'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.myOfferBookings),
      ),
      (
        icon: Iconsax.gift,
        color: const Color(0xFF7C4DFF),
        title: 'my_gifts'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.myGifts),
      ),
      (
        icon: Iconsax.medal_star,
        color: const Color(0xFFFFB800),
        title: 'my_rewards'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.myRewards),
      ),
      (
        icon: Iconsax.bus,
        color: const Color(0xFF4C83FF),
        title: 'school_trips_title'.tr(),
        onTap: () => Navigator.pushNamed(context, AppRoutes.schoolTrips),
      ),
      (
        icon: Iconsax.cake,
        color: const Color(0xFF14B8A6),
        title: 'special_bookings'.tr(),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MyEventRequestsPage()),
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: w,
                child: _BookingTile(
                  icon: item.icon,
                  color: item.color,
                  title: item.title,
                  onTap: item.onTap,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildInviteCard() {
    return _Squish(
      onTap: () => screen._showInviteFriendsDialog(context),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _ember,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.3),
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            PositionedDirectional(
              end: -24,
              top: -30,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _sun,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Iconsax.user_add,
                          color: _ink,
                          size: 22,
                        ),
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: -0.03, end: 0.03, duration: 900.ms),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'invite_friends'.tr(),
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'invite_friends_subtitle'.tr(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Iconsax.share,
                      color: Colors.white,
                      size: 16,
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

  Widget _buildLogout() {
    return _Squish(
      onTap: () => screen._showLogoutDialog(context),
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(27),
          border: Border.all(color: _ember.first, width: 2),
          boxShadow: const [BoxShadow(color: _peach, offset: Offset(0, 4))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Iconsax.logout, color: _ember.last, size: 20),
            const SizedBox(width: 8),
            Text(
              'logout'.tr(),
              style: TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 15,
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Transform.rotate(
          angle: -0.12,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: _ember),
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: _ember.last.withValues(alpha: 0.3),
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.colors,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final List<Color> colors;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Squish(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _peach, width: 2),
          boxShadow: const [BoxShadow(color: _peach, offset: Offset(0, 5))],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _brown,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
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

class _BookingTile extends StatelessWidget {
  const _BookingTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Squish(
      onTap: onTap,
      child: Container(
        height: 112,
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.25), width: 2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.2),
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Transform.rotate(
              angle: -0.1,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
            ),
            const Spacer(),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: _ink,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 2),
        boxShadow: const [BoxShadow(color: _peach, offset: Offset(0, 5))],
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1.5,
                indent: 70,
                endIndent: 16,
                color: _cream,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _brown,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
            // Material arrows mirror themselves in RTL.
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: _brown,
            ),
          ],
        ),
      ),
    );
  }
}

class _ValuePill extends StatelessWidget {
  const _ValuePill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _peach),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: _ember.last,
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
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
