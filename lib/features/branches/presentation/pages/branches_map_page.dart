import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:iconsax/iconsax.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:ui' as ui;
import '../../../home/domain/entities/branch_entity.dart';
import '../../../../core/constants/maps_constants.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/location_service_prompt.dart';
import '../../../../core/widgets/playful_backdrop.dart';
import 'package:url_launcher/url_launcher.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);
const _green = Color(0xFF2E9E5B);

class BranchesMapPage extends StatefulWidget {
  final List<BranchEntity> branches;

  final String? focusBranchId;

  const BranchesMapPage({
    super.key,
    required this.branches,
    this.focusBranchId,
  });

  @override
  State<BranchesMapPage> createState() => _BranchesMapPageState();
}

class _BranchesMapPageState extends State<BranchesMapPage>
    with SingleTickerProviderStateMixin {
  GoogleMapController? _mapController;
  Position? _userPosition;
  Set<Marker> _markers = {};
  BranchEntity? _selectedBranch;
  bool _isLoading = true;
  bool _isLoadingLocation = false;
  bool _locationPermissionGranted = false;
  String? _errorMessage;
  late AnimationController _cardController;
  late Animation<Offset> _cardSlideAnimation;
  late Animation<double> _cardFadeAnimation;

  @override
  void initState() {
    super.initState();
    _cardController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _cardSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: _cardController, curve: Curves.easeOutQuart),
        );
    _cardFadeAnimation = CurvedAnimation(
      parent: _cardController,
      curve: Curves.easeOut,
    );
    _initializeMap();
  }

  @override
  void dispose() {
    _cardController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    final branchesWithLocation = widget.branches
        .where((b) => b.latitude != null && b.longitude != null)
        .toList();

    if (branchesWithLocation.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'no_branches_with_location'.tr();
      });
      return;
    }

    await _getUserLocation();
    await _createMarkers(branchesWithLocation);
    _setInitialCameraPosition(branchesWithLocation);

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _showSnackBar(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    );
  }

  Future<bool> _requestLocationPermission() async {
    PermissionStatus status = await Permission.locationWhenInUse.status;

    if (status.isGranted || status == PermissionStatus.limited) {
      return true;
    }

    status = await Permission.locationWhenInUse.request();

    if (status.isGranted || status == PermissionStatus.limited) {
      return true;
    }

    if (status.isPermanentlyDenied) {
      final message = 'location_permission_permanently_denied'.tr();
      await _showSnackBar(message);
    }

    return false;
  }

  Future<void> _getUserLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final permissionGranted = await _requestLocationPermission();
      if (!permissionGranted) {
        if (!mounted) return;
        setState(() {
          _locationPermissionGranted = false;
          _isLoadingLocation = false;
        });
        return;
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        final message = 'location_services_disabled_enable_gps'.tr();
        await _showSnackBar(message);
        await promptEnableLocationServiceIfDisabled(context);
        if (!mounted) return;
        setState(() {
          _locationPermissionGranted = false;
          _isLoadingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _locationPermissionGranted = false;
          _isLoadingLocation = false;
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _locationPermissionGranted = true;
      });

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      setState(() {
        _locationPermissionGranted = true;
        _userPosition = position;
        _isLoadingLocation = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationPermissionGranted = false;
        _isLoadingLocation = false;
      });
      final message = 'failed_get_current_location'.tr();
      await _showSnackBar(message);
    }
  }

  Future<void> _createMarkers(List<BranchEntity> branches) async {
    final Set<Marker> markers = {};

    for (final branch in branches) {
      BitmapDescriptor icon = BitmapDescriptor.defaultMarker;

      if (branch.coverImage != null && branch.coverImage!.isNotEmpty) {
        try {
          icon = await _createMarkerIconFromNetwork(branch.coverImage!);
        } catch (e) {
          // fallback to default
        }
      }

      markers.add(
        Marker(
          markerId: MarkerId(branch.id),
          position: LatLng(branch.latitude!, branch.longitude!),
          icon: icon,
          infoWindow: InfoWindow(
            title: context.locale.languageCode == 'ar'
                ? branch.nameAr
                : branch.nameEn,
            snippet: branch.location,
          ),
          onTap: () {
            setState(() {
              _selectedBranch = branch;
            });
            _animateToBranch(branch);
            _cardController.forward(from: 0);
          },
        ),
      );
    }

    setState(() {
      _markers = markers;
    });
  }

  Future<BitmapDescriptor> _createMarkerIconFromNetwork(String imageUrl) async {
    try {
      final String fullUrl = resolveFileUrl(imageUrl);
      final response = await http.get(Uri.parse(fullUrl));

      if (response.statusCode == 200) {
        final Uint8List imageBytes = response.bodyBytes;
        return await _buildCustomMarker(imageBytes);
      }
    } catch (e) {
      // fallback
    }

    return BitmapDescriptor.defaultMarker;
  }

  Future<BitmapDescriptor> _buildCustomMarker(Uint8List imageBytes) async {
    const double markerWidth = 160;
    const double markerHeight = 190;
    const double circleRadius = 56;
    const double circleCenterY = 70;
    const double borderWidth = 6;

    final ui.Codec codec = await ui.instantiateImageCodec(
      imageBytes,
      targetHeight: 180,
      targetWidth: 180,
    );
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    final ui.Image branchImage = frameInfo.image;

    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);

    final Paint shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    final Path markerPath = Path()
      ..moveTo(markerWidth / 2, markerHeight)
      ..quadraticBezierTo(12, markerHeight * 0.75, 18, circleCenterY + 8)
      ..arcToPoint(
        Offset(markerWidth - 18, circleCenterY + 8),
        radius: const Radius.circular(circleRadius + 32),
        clockwise: false,
      )
      ..quadraticBezierTo(
        markerWidth - 12,
        markerHeight * 0.75,
        markerWidth / 2,
        markerHeight,
      )
      ..close();

    canvas.drawPath(markerPath, shadowPaint);

    final Paint backgroundPaint = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.primaryOrange, AppColors.primaryRed],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, markerWidth, markerHeight));

    canvas.drawPath(markerPath, backgroundPaint);

    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final Offset circleCenter = Offset(markerWidth / 2, circleCenterY);
    canvas.drawCircle(
      circleCenter,
      circleRadius + borderWidth / 2,
      borderPaint,
    );

    final Path clipPath = Path()
      ..addOval(Rect.fromCircle(center: circleCenter, radius: circleRadius));

    canvas.save();
    canvas.clipPath(clipPath);

    paintImage(
      canvas: canvas,
      rect: Rect.fromCircle(center: circleCenter, radius: circleRadius),
      image: branchImage,
      fit: BoxFit.cover,
    );

    canvas.restore();

    final ui.Picture picture = pictureRecorder.endRecording();
    final ui.Image markerAsImage = await picture.toImage(
      markerWidth.toInt(),
      markerHeight.toInt(),
    );
    final ByteData? byteData = await markerAsImage.toByteData(
      format: ui.ImageByteFormat.png,
    );

    if (byteData == null) {
      return BitmapDescriptor.defaultMarker;
    }

    return BitmapDescriptor.fromBytes(byteData.buffer.asUint8List());
  }

  BranchEntity? _branchMatchingFocus(List<BranchEntity> branches) {
    final id = widget.focusBranchId;
    if (id == null || id.isEmpty) return null;
    for (final b in branches) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _setInitialCameraPosition(List<BranchEntity> branches) {
    if (_userPosition != null) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_userPosition!.latitude, _userPosition!.longitude),
          MapsConstants.defaultZoom,
        ),
      );
    } else if (branches.isNotEmpty) {
      final avgLat =
          branches.map((b) => b.latitude!).reduce((a, b) => a + b) /
          branches.length;
      final avgLng =
          branches.map((b) => b.longitude!).reduce((a, b) => a + b) /
          branches.length;

      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(avgLat, avgLng),
          branches.length == 1
              ? MapsConstants.singleBranchZoom
              : MapsConstants.defaultZoom,
        ),
      );
    }
  }

  void _animateToBranch(BranchEntity branch) {
    if (branch.latitude == null || branch.longitude == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(branch.latitude!, branch.longitude!),
        MapsConstants.singleBranchZoom,
      ),
    );
  }

  Future<void> _openBranchDirections(BranchEntity branch) async {
    final lat = branch.latitude;
    final lng = branch.longitude;
    if (lat == null || lng == null) {
      await _showSnackBar('branch_coordinates_unavailable'.tr());
      return;
    }

    final destination = '$lat,$lng';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destination',
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      await _showSnackBar('could_not_open_maps'.tr());
    }
  }

  void _centerOnUserLocation() async {
    if (_userPosition != null) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_userPosition!.latitude, _userPosition!.longitude),
          MapsConstants.defaultZoom,
        ),
      );
    } else {
      await _getUserLocation();
      if (_userPosition != null) {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(_userPosition!.latitude, _userPosition!.longitude),
            MapsConstants.defaultZoom,
          ),
        );
      }
    }
  }

  void _navigateToHome() {
    Navigator.pop(context);
  }

  /// Same as tapping that branch's marker, for the pins strip under the map.
  void _selectFromStrip(BranchEntity branch) {
    HapticFeedback.selectionClick();
    setState(() => _selectedBranch = branch);
    _animateToBranch(branch);
    _cardController.forward(from: 0);
  }

  Widget _shell({required Widget child, Widget? trailing}) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(onBack: _navigateToHome, trailing: trailing),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _shell(child: const _MapLoading());

    if (_errorMessage != null) {
      return _shell(
        child: _MapError(
          message: _errorMessage!,
          onRetry: () {
            setState(() {
              _isLoading = true;
              _errorMessage = null;
            });
            _initializeMap();
          },
        ),
      );
    }

    final branchesWithLocation = widget.branches
        .where((b) => b.latitude != null && b.longitude != null)
        .toList();

    final defaultLat =
        branchesWithLocation.map((b) => b.latitude!).reduce((a, b) => a + b) /
        branchesWithLocation.length;
    final defaultLng =
        branchesWithLocation.map((b) => b.longitude!).reduce((a, b) => a + b) /
        branchesWithLocation.length;

    return _shell(
      trailing: _userPosition != null || _isLoadingLocation
          ? _LocateButton(
              loading: _isLoadingLocation,
              onTap: _centerOnUserLocation,
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: _ParchmentFrame(
          child: Stack(
            children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: LatLng(defaultLat, defaultLng),
                  zoom: branchesWithLocation.length == 1
                      ? MapsConstants.singleBranchZoom
                      : MapsConstants.defaultZoom,
                ),
                markers: _markers,
                myLocationEnabled: _locationPermissionGranted,
                myLocationButtonEnabled: false,
                mapType: MapType.normal,
                // Keep Google's zoom buttons clear of the card or the pins
                // strip, whichever sits at the bottom.
                padding: EdgeInsets.only(
                  bottom: _selectedBranch != null
                      ? 220
                      : (branchesWithLocation.length > 1 ? 90 : 0),
                ),
                onTap: (_) {
                  if (_selectedBranch != null) {
                    _cardController.reverse().then((_) {
                      setState(() => _selectedBranch = null);
                    });
                  }
                },
                onMapCreated: (GoogleMapController controller) {
                  _mapController = controller;
                  Future.delayed(const Duration(milliseconds: 500), () async {
                    if (!mounted) return;
                    final focus = _branchMatchingFocus(branchesWithLocation);
                    if (focus != null) {
                      setState(() => _selectedBranch = focus);
                      _animateToBranch(focus);
                      _cardController.forward();
                      try {
                        await controller.showMarkerInfoWindow(
                          MarkerId(focus.id),
                        );
                      } catch (_) {}
                      return;
                    }
                    _setInitialCameraPosition(branchesWithLocation);
                  });
                },
              ),
              PositionedDirectional(
                top: 12,
                start: 12,
                child: _CountFlag(count: branchesWithLocation.length),
              ),
              const PositionedDirectional(top: 10, end: 10, child: _Compass()),
              if (_selectedBranch != null)
                PositionedDirectional(
                  start: 10,
                  end: 10,
                  bottom: 10,
                  child: FadeTransition(
                    opacity: _cardFadeAnimation,
                    child: SlideTransition(
                      position: _cardSlideAnimation,
                      child: BranchMapCard(
                        branch: _selectedBranch!,
                        onClose: () {
                          _cardController.reverse().then((_) {
                            setState(() => _selectedBranch = null);
                          });
                        },
                        onDetails: () {
                          Navigator.pushNamed(
                            context,
                            '/branch-details',
                            arguments: {'branchId': _selectedBranch!.id},
                          );
                        },
                        onDirections: () =>
                            _openBranchDirections(_selectedBranch!),
                      ),
                    ),
                  ),
                )
              else if (branchesWithLocation.length > 1)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: 12,
                  child: _PinsStrip(
                    branches: branchesWithLocation,
                    onPick: _selectFromStrip,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack, this.trailing});

  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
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
              '🗺️  ${'branches_map'.tr()}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          trailing ?? const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _LocateButton extends StatelessWidget {
  const _LocateButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'my_location'.tr(),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _peach, width: 1.5),
          ),
          child: loading
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _ember.last,
                  ),
                )
              : Icon(Icons.my_location_rounded, color: _ember.last, size: 20),
        ),
      ),
    );
  }
}

/// The map sits on a sheet of old paper: a peach margin with a dashed
/// inner edge, like a treasure map pinned to the page.
class _ParchmentFrame extends StatelessWidget {
  const _ParchmentFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: const _DashedEdgePainter(),
        child: ClipRRect(borderRadius: BorderRadius.circular(24), child: child),
      ),
    ).animate().fadeIn(duration: 350.ms).scaleXY(begin: 0.97, end: 1);
  }
}

class _DashedEdgePainter extends CustomPainter {
  const _DashedEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(24),
    );
    final paint = Paint()
      ..color = _brown.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (double d = 0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedEdgePainter oldDelegate) => false;
}

/// A little flag stuck in the map corner with how many branches are on it.
class _CountFlag extends StatelessWidget {
  const _CountFlag({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _peach, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🚩', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            '${'branches_count'.tr()}: $count',
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 250.ms).slideX(begin: -0.2, end: 0);
  }
}

class _Compass extends StatelessWidget {
  const _Compass();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: _peach, width: 1.5),
        ),
        child: const Text('🧭', style: TextStyle(fontSize: 20))
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .rotate(begin: -0.04, end: 0.04, duration: 1600.ms),
      ),
    );
  }
}

/// Numbered pins along the bottom of the map; tapping one opens its sign.
class _PinsStrip extends StatelessWidget {
  const _PinsStrip({required this.branches, required this.onPick});

  final List<BranchEntity> branches;
  final ValueChanged<BranchEntity> onPick;

  @override
  Widget build(BuildContext context) {
    final ar = context.locale.languageCode == 'ar';
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: branches.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final b = branches[i];
          return GestureDetector(
                onTap: () => onPick(b),
                child: Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 14, 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: _peach, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: _ember),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontFamily: 'MontserratArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ar ? b.nameAr : b.nameEn,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .animate(delay: (60 * i).ms)
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.4, end: 0, curve: Curves.easeOutBack);
        },
      ),
    );
  }
}

class _MapLoading extends StatelessWidget {
  const _MapLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🧭', style: TextStyle(fontSize: 60))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.08, end: 0.08, duration: 700.ms),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              5,
              (i) =>
                  Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _ember[i.isEven ? 0 : 1],
                        ),
                      )
                      .animate(
                        delay: (120 * i).ms,
                        onPlay: (c) => c.repeat(reverse: true),
                      )
                      .fade(begin: 0.2, end: 1, duration: 500.ms),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'loading_map'.tr(),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapError extends StatelessWidget {
  const _MapError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 110,
                height: 110,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _peach, width: 2),
                ),
                child: const Text('🗺️', style: TextStyle(fontSize: 54)),
              ),
              PositionedDirectional(
                top: -4,
                end: -4,
                child: const Text('❓', style: TextStyle(fontSize: 30))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .moveY(begin: -3, end: 3, duration: 900.ms),
              ),
            ],
          ).animate().scaleXY(begin: 0.6, end: 1, curve: Curves.easeOutBack),
          const SizedBox(height: 22),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
              height: 1.5,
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
                boxShadow: [
                  BoxShadow(
                    color: _ember.last.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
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

/// The selected branch as a signpost: a pin photo with its name, then two
/// arrow-shaped planks pointing to details and to directions.
class BranchMapCard extends StatelessWidget {
  final BranchEntity branch;
  final VoidCallback onClose;
  final VoidCallback onDetails;
  final VoidCallback onDirections;

  const BranchMapCard({
    super.key,
    required this.branch,
    required this.onClose,
    required this.onDetails,
    required this.onDirections,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = resolveFileUrl(
      branch.coverImage ??
          ((branch.images != null && branch.images!.isNotEmpty)
              ? branch.images!.first
              : null),
    );

    final isOpen = branch.status == 'active';
    final displayName = context.locale.languageCode == 'ar'
        ? branch.nameAr
        : branch.nameEn;
    final rated = branch.rating != null && branch.rating! > 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _peach, width: 2),
        boxShadow: [
          BoxShadow(
            color: _ember.last.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PinPhoto(url: imageUrl),
              const SizedBox(width: 12),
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
                      ),
                    ),
                    if (branch.location.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '📍 ${branch.location}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'MontserratArabic',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _brown,
                        ),
                      ),
                    ],
                    if (isOpen || rated) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (isOpen)
                            _Chip(
                              color: _green,
                              leading: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: _green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              label: 'open'.tr(),
                            ),
                          if (rated)
                            _Chip(
                              color: const Color(0xFFB7791F),
                              fill: _sun.withValues(alpha: 0.22),
                              leading: const Text(
                                '⭐',
                                style: TextStyle(fontSize: 11),
                              ),
                              label:
                                  '${branch.rating!.toStringAsFixed(1)}'
                                  '${(branch.reviewsCount ?? 0) > 0 ? ' (${branch.reviewsCount})' : ''}',
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onClose,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _cream,
                    shape: BoxShape.circle,
                    border: Border.all(color: _peach, width: 1.5),
                  ),
                  child: const Icon(Icons.close_rounded, size: 18, color: _ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SignPlank(
                  label: 'view_details'.tr(),
                  icon: Iconsax.document_text,
                  primary: true,
                  pointsToEnd: true,
                  onTap: onDetails,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SignPlank(
                  label: 'view_on_map'.tr(),
                  icon: Iconsax.map_1,
                  primary: false,
                  pointsToEnd: false,
                  onTap: onDirections,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PinPhoto extends StatelessWidget {
  const _PinPhoto({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: _peach,
      child: Center(child: Text('🏰', style: TextStyle(fontSize: 28))),
    );
    return Container(
      width: 66,
      height: 66,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _ember,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: url.isNotEmpty
              ? Image.network(
                  url,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return ColoredBox(
                      color: _peach,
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
                    );
                  },
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback,
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.color,
    required this.leading,
    required this.label,
    this.fill,
  });

  final Color color;
  final Color? fill;
  final Widget leading;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill ?? color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// An arrow-shaped plank like the boards on a signpost. [pointsToEnd] turns
/// the tip towards the reading end, so it flips with the layout direction.
class _SignPlank extends StatelessWidget {
  const _SignPlank({
    required this.label,
    required this.icon,
    required this.primary,
    required this.pointsToEnd,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool primary;
  final bool pointsToEnd;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final fg = primary ? Colors.white : _ink;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: ClipPath(
        clipper: _PlankClipper(pointRight: pointsToEnd != rtl),
        child: Container(
          height: 48,
          padding: EdgeInsetsDirectional.only(
            start: pointsToEnd ? 10 : 20,
            end: pointsToEnd ? 20 : 10,
          ),
          decoration: BoxDecoration(
            gradient: primary ? const LinearGradient(colors: _ember) : null,
            color: primary ? null : _peach,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 6),
              // Shrink rather than cut the label on narrow planks.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'MontserratArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: fg,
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
}

class _PlankClipper extends CustomClipper<Path> {
  const _PlankClipper({required this.pointRight});

  final bool pointRight;

  @override
  Path getClip(Size size) {
    const tip = 16.0;
    const r = 10.0;
    final w = size.width;
    final h = size.height;
    double x(double v) => pointRight ? v : w - v;
    return Path()
      ..moveTo(x(r), 0)
      ..lineTo(x(w - tip), 0)
      ..lineTo(x(w), h / 2)
      ..lineTo(x(w - tip), h)
      ..lineTo(x(r), h)
      ..quadraticBezierTo(x(0), h, x(0), h - r)
      ..lineTo(x(0), r)
      ..quadraticBezierTo(x(0), 0, x(r), 0)
      ..close();
  }

  @override
  bool shouldReclip(_PlankClipper oldClipper) =>
      oldClipper.pointRight != pointRight;
}
