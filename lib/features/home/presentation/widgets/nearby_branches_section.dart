import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:iconsax/iconsax.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/branch_entity.dart';
import '../../../branches/presentation/pages/branches_map_page.dart';
import '../../../../core/utils/url_utils.dart';
import 'package:cached_network_image/cached_network_image.dart';

const _violet = Color(0xFF7C4DFF);
const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _brown = Color(0xFF8A6A4A);

/// Nearby branches, "Playful" style: a sticker header with a radar that pulses
/// while locating, and a swipeable row of postcard-like branch cards sorted by
/// distance, the closest one wearing a «الأقرب» sticker.
class NearbyBranchesSection extends StatefulWidget {
  final List<BranchEntity> branches;
  final VoidCallback? onViewAll;

  const NearbyBranchesSection({
    super.key,
    required this.branches,
    this.onViewAll,
  });

  @override
  State<NearbyBranchesSection> createState() => _NearbyBranchesSectionState();
}

class _NearbyBranchesSectionState extends State<NearbyBranchesSection> {
  late List<BranchEntity> _sortedBranches;
  final Map<String, double> _branchDistances = {};
  bool _isLoadingLocation = false;
  String? _locationMessage;

  @override
  void initState() {
    super.initState();
    _sortedBranches = List.from(widget.branches);
    _fetchNearbyBranches();
  }

  @override
  void didUpdateWidget(covariant NearbyBranchesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.branches != widget.branches) {
      _sortedBranches = List.from(widget.branches);
      _branchDistances.clear();
      _fetchNearbyBranches();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.branches.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: _isLoadingLocation || _locationMessage != null
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: _buildLocationNote(),
                )
              : const SizedBox(width: double.infinity),
        ),
        SizedBox(
          height: 318,
          child: ListView.separated(
            // Let the «الأقرب» sticker and distance bubble overflow upwards
            // over the header instead of being cut at the list's edge.
            clipBehavior: Clip.none,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            itemCount: _sortedBranches.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final branch = _sortedBranches[index];
              return _buildBranchCard(
                    branch,
                    _branchDistances[branch.id],
                    index,
                  )
                  .animate(key: ValueKey(branch.id))
                  .fadeIn(delay: (index * 90).ms, duration: 350.ms)
                  .slideX(
                    begin: 0.35,
                    delay: (index * 90).ms,
                    duration: 900.ms,
                    curve: Curves.elasticOut,
                  );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _RadarBadge(scanning: _isLoadingLocation),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.rotate(
                  angle: -0.025,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _violet, width: 2),
                    ),
                    child: Text(
                      'nearby_branches'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _violet,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'closest_to_you'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _brown,
                  ),
                ),
              ],
            ),
          ),
          if (widget.onViewAll != null)
            _Pressable(
              onTap: widget.onViewAll!,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _violet, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: _violet.withValues(alpha: 0.35),
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'view_all'.tr(),
                      style: const TextStyle(
                        color: _violet,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 11,
                          color: _violet,
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveX(begin: 0, end: 3, duration: 600.ms),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLocationNote() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _violet.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          if (_isLoadingLocation)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _violet,
              ),
            )
          else
            const Icon(Iconsax.info_circle, size: 16, color: _violet),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isLoadingLocation
                  ? 'detecting_location'.tr()
                  : _locationMessage ?? '',
              style: const TextStyle(
                color: _brown,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBranchCard(BranchEntity branch, double? distance, int index) {
    final isNearest = index == 0 && distance != null;
    final active = branch.status == 'active';
    final name = context.locale.languageCode == 'ar'
        ? branch.nameAr
        : branch.nameEn;

    return _Pressable(
      onTap: () => _onBranchTap(branch),
      child: SizedBox(
        width: 236,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: isNearest ? const Color(0xFFFFC23D) : Colors.white,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isNearest ? _ember.first : _violet).withValues(
                      alpha: 0.18,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 140,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildBranchImage(branch),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Color(0x66000000)],
                                  stops: [0.5, 1],
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              bottom: 8,
                              start: 8,
                              child: _StatusPill(active: active),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF2B1A0E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Iconsax.location,
                                size: 13,
                                color: _brown,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  branch.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _brown,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Expanded(
                                child: _Pressable(
                                  onTap: () => _onBranchTap(branch),
                                  child: Container(
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: _ember,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _ember.last.withValues(
                                            alpha: 0.35,
                                          ),
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Iconsax.ticket,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'book_now'.tr(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _Pressable(
                                onTap: () => _openMapsForBranch(branch),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _violet.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _violet.withValues(alpha: 0.4),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.directions_rounded,
                                    size: 18,
                                    color: _violet,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (distance != null)
              PositionedDirectional(
                top: -8,
                end: 14,
                child: _DistanceBubble(distance: distance),
              ),
            if (isNearest)
              PositionedDirectional(
                top: -12,
                start: -6,
                child: _NearestSticker(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchImage(BranchEntity branch) {
    final img =
        branch.coverImage ??
        (branch.images?.isNotEmpty == true ? branch.images!.first : null);
    final placeholder = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _violet.withValues(alpha: 0.25),
            _ember.first.withValues(alpha: 0.25),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Iconsax.building_4, size: 40, color: Colors.white),
      ),
    );
    if (img == null || img.isEmpty) return placeholder;

    return CachedNetworkImage(
      imageUrl: resolveFileUrl(img),
      fit: BoxFit.cover,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }

  Future<void> _fetchNearbyBranches() async {
    if (_sortedBranches.isEmpty) return;
    setState(() {
      _isLoadingLocation = true;
      _locationMessage = null;
    });

    final permissionGranted = await _ensurePermission();
    if (!mounted) return;
    if (!permissionGranted) {
      setState(() {
        _isLoadingLocation = false;
        _locationMessage = 'location_permission_required'.tr();
      });
      return;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!mounted) return;
    if (!serviceEnabled) {
      setState(() {
        _isLoadingLocation = false;
        _locationMessage = 'enable_location_services'.tr();
      });
      return;
    }

    LocationPermission geoPerm = await Geolocator.checkPermission();
    if (!mounted) return;
    if (geoPerm == LocationPermission.denied) {
      geoPerm = await Geolocator.requestPermission();
      if (!mounted) return;
    }
    if (geoPerm == LocationPermission.denied ||
        geoPerm == LocationPermission.deniedForever) {
      setState(() {
        _isLoadingLocation = false;
        _locationMessage = 'location_permission_required'.tr();
      });
      return;
    }

    try {
      Position position;
      try {
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 25),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition() ?? Position(
            longitude: 0,
            latitude: 0,
            timestamp: DateTime.now(),
            accuracy: 0,
            altitude: 0,
            heading: 0,
            speed: 0,
            speedAccuracy: 0,
            altitudeAccuracy: 0,
            headingAccuracy: 0,
        );
      }
      if (!mounted) return;

      final branchesWithCoords = _sortedBranches
          .where((b) => b.latitude != null && b.longitude != null)
          .toList();

      final branchesWithoutCoords = _sortedBranches
          .where((b) => b.latitude == null || b.longitude == null)
          .toList();

      for (final branch in branchesWithCoords) {
        final distanceMeters = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          branch.latitude!,
          branch.longitude!,
        );
        _branchDistances[branch.id] = distanceMeters / 1000.0;
      }

      branchesWithCoords.sort((a, b) {
        final distA = _branchDistances[a.id] ?? double.infinity;
        final distB = _branchDistances[b.id] ?? double.infinity;
        return distA.compareTo(distB);
      });

      if (!mounted) return;
      setState(() {
        _sortedBranches = [...branchesWithCoords, ...branchesWithoutCoords];
        _isLoadingLocation = false;
        _locationMessage = _branchDistances.isEmpty
            ? 'no_location_data'.tr()
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingLocation = false;
        _locationMessage = 'location_error'.tr();
      });
    }
  }

  Future<bool> _ensurePermission() async {
    PermissionStatus status = await Permission.location.status;

    if (status.isGranted || status == PermissionStatus.limited) {
      return true;
    }

    status = await Permission.location.request();

    if (status.isGranted || status == PermissionStatus.limited) {
      return true;
    }

    if (status.isPermanentlyDenied) {
      await openAppSettings();
    }

    return false;
  }


  void _onBranchTap(BranchEntity branch) {
    Navigator.of(
      context,
    ).pushNamed('/branch-details', arguments: {'branchId': branch.id});
  }

  void _openMapsForBranch(BranchEntity branch) {
    if (branch.latitude == null || branch.longitude == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('branch_coordinates_unavailable'.tr())),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BranchesMapPage(
          branches: widget.branches,
          focusBranchId: branch.id,
        ),
      ),
    );
  }
}

/// Header badge: a location pin with sonar rings that pulse while locating.
class _RadarBadge extends StatelessWidget {
  const _RadarBadge({required this.scanning});

  final bool scanning;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: _violet,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(22),
          topRight: Radius.circular(14),
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(22),
        ),
        boxShadow: [
          BoxShadow(
            color: _violet.withValues(alpha: 0.4),
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: const Icon(Iconsax.location, color: Colors.white, size: 22)
          .animate(onPlay: (c) => c.repeat())
          .moveY(begin: 0, end: -4, duration: 450.ms, curve: Curves.easeOut)
          .then()
          .moveY(begin: 0, end: 4, duration: 450.ms, curve: Curves.bounceOut)
          .then(delay: 1200.ms),
    );

    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (scanning)
            for (final delay in [0, 600])
              Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: _violet, width: 2),
                    ),
                  )
                  .animate(onPlay: (c) => c.repeat())
                  .scaleXY(begin: 1, end: 2, delay: delay.ms, duration: 1200.ms)
                  .fadeOut(delay: delay.ms, duration: 1200.ms),
          badge,
        ],
      ),
    );
  }
}

class _DistanceBubble extends StatelessWidget {
  const _DistanceBubble({required this.distance});

  final double distance;

  @override
  Widget build(BuildContext context) {
    return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _ember.first, width: 2),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.35),
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.near_me_rounded, size: 13, color: _ember.last),
              const SizedBox(width: 4),
              Text(
                '${distance.toStringAsFixed(1)} ${'km'.tr()}',
                style: TextStyle(
                  color: _ember.last,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        )
        .animate()
        .scaleXY(
          begin: 0,
          end: 1,
          delay: 400.ms,
          duration: 700.ms,
          curve: Curves.elasticOut,
        );
  }
}

class _NearestSticker extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
          angle: -0.18,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFC23D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(color: Color(0x40000000), offset: Offset(0, 3)),
              ],
            ),
            child: Text(
              '🏆 ${'closest_to_you'.tr()}',
              style: const TextStyle(
                color: Color(0xFF3A1A00),
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .rotate(begin: -0.02, end: 0.02, duration: 900.ms);
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF00B894) : const Color(0xFFFFA000);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
            active ? 'active'.tr() : 'inactive'.tr(),
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Squishes down while pressed.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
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
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
