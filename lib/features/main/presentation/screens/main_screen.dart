import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax/iconsax.dart';
import 'package:easy_localization/easy_localization.dart';
import '../cubit/main_navigation_cubit.dart';
import '../cubit/main_navigation_state.dart';
import '../../../home/presentation/pages/home_tabs_page.dart';
import '../../../../core/widgets/notch_nav_bar.dart';
import 'category_screen.dart';
import 'profile_tab_screen.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => MainNavigationCubit(),
      child: const MainScreenView(),
    );
  }
}

class MainScreenView extends StatefulWidget {
  const MainScreenView({super.key});

  @override
  State<MainScreenView> createState() => _MainScreenViewState();
}

class _MainScreenViewState extends State<MainScreenView> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (authContext, authState) {
        final isGuest = authState is Guest;

        return BlocBuilder<MainNavigationCubit, MainNavigationState>(
          builder: (context, state) {
            final cubit = context.read<MainNavigationCubit>();
            final pages = isGuest
                ? [const HomeTabsPage(), const CategoryScreen()]
                : [
                    const HomeTabsPage(),
                    const CategoryScreen(),
                    const ProfileTabScreen(),
                  ];

            // Keep index valid if available tabs changed after auth state updates.
            final safeIndex = pages.isEmpty
                ? 0
                : cubit.currentIndex.clamp(0, pages.length - 1);

            if (safeIndex != cubit.currentIndex) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  cubit.changeTab(safeIndex);
                }
              });
            }

            return PopScope(
              canPop: false, // منع الرجوع للخلف
              child: Scaffold(
                extendBody: true,
                body: Stack(
                  children: [
                    IndexedStack(
                      index: safeIndex,
                      children: pages,
                    ),
                    Positioned(
                      left: 16.0,
                      right: 16.0,
                      bottom: MediaQuery.of(context).padding.bottom > 0
                          ? MediaQuery.of(context).padding.bottom + 8.0
                          : 24.0,
                      child: NotchNavBar(
                        items: [
                          NavItemSpec(
                            icon: Iconsax.home,
                            activeIcon: Iconsax.home_15,
                            label: 'home'.tr(),
                          ),
                          NavItemSpec(
                            icon: Iconsax.category,
                            activeIcon: Iconsax.category_25,
                            label: 'branches'.tr(),
                          ),
                          if (!isGuest)
                            NavItemSpec(
                              icon: Iconsax.profile_circle,
                              activeIcon: Iconsax.profile_circle5,
                              label: 'profile'.tr(),
                            ),
                        ],
                        selectedIndex: safeIndex,
                        onTap: (index) {
                          if (isGuest) {
                            // For guests, only allow access to home (0) and branches (1)
                            if (index == 0 || index == 1) {
                              cubit.changeTab(index);
                            } else {
                              Navigator.pushNamed(context, '/login');
                            }
                          } else {
                            // The profile shows wallet balance and points: fetch them fresh.
                            if (index == 2) {
                              context.read<AuthCubit>().refreshProfileSilent();
                            }
                            cubit.changeTab(index);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
