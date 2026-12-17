import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconsax/iconsax.dart';
import '../../../branches/presentation/cubit/branches_cubit.dart';
import '../../../branches/presentation/cubit/branches_state.dart';
import '../../../branches/data/branches_api.dart';
import '../../../branches/data/branches_repository.dart';
import '../../../branches/presentation/widgets/branch_list_card.dart';
import '../../../branches/presentation/pages/branches_map_page.dart';
import '../../../home/domain/entities/branch_entity.dart';
import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _sun = Color(0xFFFFC23D);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);

class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BranchesCubit(repository: BranchesRepositoryImpl(api: BranchesApi()))
            ..loadAll(),
      child: const _CategoryView(),
    );
  }
}

class _CategoryView extends StatefulWidget {
  const _CategoryView();

  @override
  State<_CategoryView> createState() => _CategoryViewState();
}

class _CategoryViewState extends State<_CategoryView> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<BranchEntity> _filterBranches(List<BranchEntity> branches) {
    var filtered = branches;

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((b) {
        return b.nameAr.toLowerCase().contains(query) ||
            b.nameEn.toLowerCase().contains(query) ||
            b.location.toLowerCase().contains(query);
      }).toList();
    }

    switch (_selectedFilter) {
      case 'open':
        filtered = filtered.where((b) => b.status == 'active').toList();
        break;
    }

    return filtered;
  }

  void _openBranch(BuildContext context, String branchId) {
    Navigator.pushNamed(
      context,
      '/branch-details',
      arguments: {'branchId': branchId},
    );
  }

  void _openMap(BuildContext context, List<BranchEntity> branches) {
    if (branches.isEmpty) return;
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BranchesMapPage(branches: branches)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomOverlap = MediaQuery.paddingOf(context).bottom + 110;

    return ColoredBox(
      color: kPlayfulCream,
      child: BlocBuilder<BranchesCubit, BranchesState>(
        builder: (context, state) {
          List<Widget> sliversAfterHeader() {
            if (state.loading && state.branches.isEmpty) {
              return [
                SliverList.builder(
                  itemCount: 3,
                  itemBuilder: (_, _) => const _CardSkeleton(),
                ),
              ];
            }

            if (state.error != null && state.branches.isEmpty) {
              return [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildErrorState(state.error!),
                ),
              ];
            }

            final filteredBranches = _filterBranches(state.branches);

            if (filteredBranches.isEmpty) {
              return [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(),
                ),
              ];
            }

            return [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(0, 4, 0, bottomOverlap),
                sliver: SliverList.builder(
                  itemCount: filteredBranches.length,
                  itemBuilder: (context, index) {
                    final b = filteredBranches[index];
                    return BranchListCard(
                          // Re-key on filter/search so the list re-enters.
                          key: ValueKey('$_selectedFilter|$_searchQuery|${b.id}'),
                          branch: b,
                          onTap: () => _openBranch(context, b.id),
                        )
                        .animate()
                        .fadeIn(
                          delay: (60 * index.clamp(0, 6)).ms,
                          duration: 350.ms,
                        )
                        .slideY(
                          begin: 0.18,
                          end: 0,
                          delay: (60 * index.clamp(0, 6)).ms,
                          duration: 500.ms,
                          curve: Curves.easeOutBack,
                        );
                  },
                ),
              ),
            ];
          }

          return RefreshIndicator(
            onRefresh: () => context.read<BranchesCubit>().loadAll(),
            color: _ember.last,
            edgeOffset: MediaQuery.paddingOf(context).top,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(child: _buildHeader(context, state)),
                SliverToBoxAdapter(child: _buildFilters(state.branches)),
                ...sliversAfterHeader(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, BranchesState state) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: top + 228,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _AnimatedBackdrop(),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 18, 20, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                            'explore'.tr(),
                            style: const TextStyle(
                              fontFamily: 'MontserratArabic',
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.1,
                              shadows: [
                                Shadow(
                                  color: Color(0x55A00000),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                          )
                          .animate()
                          .fadeIn(duration: 400.ms)
                          .slideX(begin: 0.2, end: 0, curve: Curves.easeOutBack),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                                constraints: const BoxConstraints(minWidth: 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _sun,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  '${state.branches.length}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: _ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              )
                              .animate(target: state.branches.isEmpty ? 0 : 1)
                              .scaleXY(
                                begin: 0,
                                end: 1,
                                curve: Curves.elasticOut,
                                duration: 900.ms,
                              ),
                          const SizedBox(width: 8),
                          Text(
                            'branches_count'.tr(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'MontserratArabic',
                            ),
                          ),
                        ],
                      ).animate().fadeIn(delay: 150.ms, duration: 400.ms),
                    ],
                  ),
                ),
                _MapButton(
                  onTap: state.branches.isEmpty
                      ? null
                      : () => _openMap(context, state.branches),
                ),
              ],
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 22,
            child: _buildSearchField()
                .animate()
                .fadeIn(delay: 200.ms, duration: 400.ms)
                .slideY(begin: 0.5, end: 0, curve: Curves.easeOutBack),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE3C7), width: 2),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.25),
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          fontFamily: 'MontserratArabic',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
        decoration: InputDecoration(
          hintText: 'search_branches'.tr(),
          hintStyle: const TextStyle(
            fontFamily: 'MontserratArabic',
            color: Color(0xFFB89C80),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, end: 6),
            child: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: _ember),
              ),
              child: const Icon(
                Iconsax.search_normal_1,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 52),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: _brown,
                    size: 20,
                  ),
                ).animate().scaleXY(begin: 0, end: 1, curve: Curves.easeOutBack),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 17),
        ),
      ),
    );
  }

  Widget _buildFilters(List<BranchEntity> branches) {
    final openCount = branches.where((b) => b.status == 'active').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 6),
      child: Row(
        children: [
          _FilterChip(
            label: 'all'.tr(),
            icon: Iconsax.element_4,
            count: branches.length,
            selected: _selectedFilter == 'all',
            onTap: () => setState(() => _selectedFilter = 'all'),
          ),
          const SizedBox(width: 10),
          _FilterChip(
            label: 'open_now'.tr(),
            icon: Iconsax.clock,
            count: openCount,
            selected: _selectedFilter == 'open',
            onTap: () => setState(() => _selectedFilter = 'open'),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms, duration: 400.ms);
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 140),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFE3C7), width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: _ember.first.withValues(alpha: 0.25),
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Iconsax.search_status,
                  size: 50,
                  color: _ember.first,
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: -8, duration: 900.ms, curve: Curves.easeInOut)
              .rotate(begin: -0.02, end: 0.02, duration: 900.ms),
          const SizedBox(height: 22),
          Text(
            'no_branches_found'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _ink,
              fontFamily: 'MontserratArabic',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'check_back_later'.tr(),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _brown,
              fontFamily: 'MontserratArabic',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 140),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE5E5),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Icon(Iconsax.danger, size: 44, color: _ember.last),
              )
              .animate()
              .scaleXY(begin: 0, end: 1, curve: Curves.elasticOut, duration: 900.ms)
              .then()
              .shake(hz: 3, duration: 400.ms),
          const SizedBox(height: 20),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFamily: 'MontserratArabic',
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () => context.read<BranchesCubit>().loadAll(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _ember),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.35),
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'retry'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'MontserratArabic',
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

/// The home page's rolling wave and confetti, reused as this tab's header.
class _AnimatedBackdrop extends StatefulWidget {
  const _AnimatedBackdrop();

  @override
  State<_AnimatedBackdrop> createState() => _AnimatedBackdropState();
}

class _AnimatedBackdropState extends State<_AnimatedBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        painter: PlayfulWavePainter(_c.value),
        foregroundPainter: PlayfulConfettiPainter(_c.value),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: 'view_on_map'.tr(),
        child: Column(
          children: [
            Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(24),
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0x40A00000), offset: Offset(0, 5)),
                    ],
                  ),
                  child: Icon(Iconsax.map_1, color: _ember.last, size: 26),
                )
                .animate(onPlay: (c) => c.repeat())
                .rotate(begin: 0, end: 0.04, duration: 150.ms)
                .then()
                .rotate(begin: 0.04, end: -0.04, duration: 300.ms)
                .then()
                .rotate(begin: -0.04, end: 0, duration: 150.ms)
                .then(delay: 2200.ms),
            const SizedBox(height: 6),
            Text(
              'map'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                fontFamily: 'MontserratArabic',
              ),
            ),
          ],
        ),
      ),
    ).animate().scaleXY(
      begin: 0.3,
      end: 1,
      curve: Curves.elasticOut,
      duration: 1100.ms,
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!selected) HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedScale(
        scale: selected ? 1.04 : 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 9, 9),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _ember,
                  )
                : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? Colors.white : const Color(0xFFFFE3C7),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? _ember.last.withValues(alpha: 0.35)
                    : _ember.first.withValues(alpha: 0.12),
                offset: Offset(0, selected ? 5 : 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: selected ? Colors.white : _brown),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : _ink,
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                constraints: const BoxConstraints(minWidth: 24),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? _sun : const Color(0xFFFFF0E0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBD6),
        borderRadius: BorderRadius.circular(8),
      ),
    );

    return Container(
          margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFFFE3C7), width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 158,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEBD6),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [bar(150, 16), const SizedBox(height: 8), bar(210, 12)],
                ),
              ),
            ],
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 1300.ms, color: Colors.white70);
  }
}
