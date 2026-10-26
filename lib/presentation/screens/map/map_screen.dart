import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/active_spawn.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/spawn_provider.dart';
import '../../widgets/debug_location_sheet.dart';
import '../catch/catch_screen.dart';
import '../auth/login_screen.dart';
import 'widgets/co_marker_widget.dart';
import 'widgets/geofence_warning_banner.dart';
import 'widgets/mock_location_banner.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _radarPulseController;
  late Animation<double> _radarRadiusAnimation;
  late Animation<double> _radarOpacityAnimation;
  bool _isTransitioningCampus = false;

  void _switchCampus(DtuCampus campus) {
    if (!mounted) return;
    setState(() {
      _isTransitioningCampus = true;
    });
    ref.read(locationProvider.notifier).simulateLocation(campus.center);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.move(campus.center, 18.0);
      setState(() {
        _isTransitioningCampus = false;
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _radarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _radarRadiusAnimation = Tween<double>(begin: 5.0, end: 25.0).animate(
      CurvedAnimation(parent: _radarPulseController, curve: Curves.easeOutQuad),
    );

    _radarOpacityAnimation = Tween<double>(begin: 0.7, end: 0.0).animate(
      CurvedAnimation(parent: _radarPulseController, curve: Curves.easeOutQuad),
    );
  }

  @override
  void dispose() {
    _radarPulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onCoMarkerTapped(ActiveSpawn spawn) {
    final location = ref.read(locationProvider);

    // 1. Anti-Cheat Check: Mock Location
    if (location.isMockLocation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phát hiện giả lập GPS (Mock Location)! Không thể bắt.'),
          backgroundColor: GameColors.warningRed,
        ),
      );
      return;
    }

    // 2. Geofence Check: Out of Campus (>250m)
    if (location.isOutOfCampus) {
      final campusName = location.currentCampus?.name ?? 'cơ sở DTU';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bạn đang ở ngoài $campusName! Hãy vào trường để bắt Cò.'),
          backgroundColor: GameColors.warningRed,
        ),
      );
      return;
    }

    // 3. Proximity Check: <= 25m radar range
    if (!spawn.isWithinRadar) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mục tiêu ở cách ${spawn.distanceToUser?.toStringAsFixed(0)}m. Hãy tiến lại gần trong bán kính 25m!',
          ),
          backgroundColor: GameColors.surfaceLight,
        ),
      );
      return;
    }

    // 4. Open 2D Catch Screen Mini-game
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => CatchScreen(spawn: spawn),
      ),
    );
  }

  void _showCampusPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: GameColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chọn Cơ Sở DTU',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Di chuyển camera hoặc dịch chuyển vị trí đến cơ sở:',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                ),
                const SizedBox(height: 16),
                ...AppConfig.campuses.map((c) {
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: const Icon(Icons.school_rounded, color: GameColors.dtuSecondary),
                    title: Text(
                      c.name,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      c.address,
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                    ),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GameColors.dtuPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _switchCampus(c);
                      },
                      child: const Text('Bay Đến', style: TextStyle(fontSize: 11, color: Colors.white)),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  LatLngBounds _getCameraBounds(DtuCampus? campus) {
    if (campus?.id == '03_quang_trung') {
      return AppConfig.quangTrungBounds;
    }
    return AppConfig.hoaKhanhNamBounds;
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationProvider);
    final spawnState = ref.watch(spawnProvider);
    final authState = ref.watch(authProvider);
    final userPos = locationState.currentPosition;
    final cameraBounds = _getCameraBounds(locationState.currentCampus);

    // Listen for location changes (e.g. from DebugLocationSheet) to smoothly move camera
    ref.listen<LocationState>(locationProvider, (previous, next) {
      if (previous != null &&
          previous.currentCampus?.id != next.currentCampus?.id &&
          next.currentCampus != null) {
        _switchCampus(next.currentCampus!);
      } else if (previous != null &&
          next.isSimulated &&
          previous.currentPosition != next.currentPosition) {
        _mapController.move(next.currentPosition, 18.0);
      }
    });

    return Scaffold(
      backgroundColor: GameColors.background,
      body: Stack(
        children: [
          // 1. FlutterMap with CartoDB Voyager Raster Tiles & Camera Bounds Lock
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: userPos,
              initialZoom: 18.0,
              minZoom: 15.0,
              maxZoom: 19.5,
              cameraConstraint: _isTransitioningCampus
                  ? const CameraConstraint.unconstrained()
                  : CameraConstraint.containCenter(
                      bounds: cameraBounds,
                    ),
            ),
            children: [
              // Tile Layer (CartoDB Voyager)
              TileLayer(
                urlTemplate: AppConfig.mapTileUrlTemplate,
                subdomains: AppConfig.mapSubdomains,
                userAgentPackageName: 'com.dtu.co_dtu',
                retinaMode: RetinaMode.isHighDensity(context),
              ),

              // 2. Geofence Circles: 250m Allowed Radius at all Campus Centers
              CircleLayer(
                circles: AppConfig.campuses.map((campus) {
                  return CircleMarker(
                    point: campus.center,
                    radius: campus.radiusMeters,
                    useRadiusInMeter: true,
                    color: GameColors.dtuPrimary.withOpacity(0.08),
                    borderColor: GameColors.dtuPrimary.withOpacity(0.4),
                    borderStrokeWidth: 2.0,
                  );
                }).toList(),
              ),

              // 3. Dynamic Animated 25m Radar Pulse Circle around User
              AnimatedBuilder(
                animation: _radarPulseController,
                builder: (context, child) {
                  return CircleLayer(
                    circles: [
                      // Expanding radar wave
                      CircleMarker(
                        point: userPos,
                        radius: _radarRadiusAnimation.value,
                        useRadiusInMeter: true,
                        color: GameColors.radarPulse
                            .withOpacity(_radarOpacityAnimation.value * 0.3),
                        borderColor: GameColors.radarPulse
                            .withOpacity(_radarOpacityAnimation.value),
                        borderStrokeWidth: 1.5,
                      ),
                      // Solid 25m maximum radar boundary
                      CircleMarker(
                        point: userPos,
                        radius: AppConfig.pulseRadarRadiusMeters,
                        useRadiusInMeter: true,
                        color: Colors.transparent,
                        borderColor: GameColors.radarPulse.withOpacity(0.25),
                        borderStrokeWidth: 1.0,
                      ),
                    ],
                  );
                },
              ),

              // 4. Spawns Markers Layer
              MarkerLayer(
                markers: [
                  // User Avatar Marker
                  Marker(
                    point: userPos,
                    width: 50,
                    height: 50,
                    child: _buildUserAvatarMarker(),
                  ),

                  // Cò Active Spawns Markers
                  ...spawnState.spawns.map((spawn) {
                    return Marker(
                      point: spawn.coordinates,
                      width: 72,
                      height: 76,
                      child: CoMarkerWidget(
                        spawn: spawn,
                        onTap: () => _onCoMarkerTapped(spawn),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),

          // 5. Top Status Overlay & Warning Banners
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopBar(
                  authState.profile.totalCatches,
                  locationState.currentCampus,
                  locationState.isOutOfCampus,
                ),

                // Geofence Out-of-Campus Banner (>250m)
                if (locationState.isOutOfCampus)
                  GeofenceWarningBanner(
                    distanceMeters: locationState.distanceToCampusCenter,
                    campusName: locationState.currentCampus?.name ?? 'cơ sở DTU',
                    onTeleportToCampus: () {
                      final targetCampus =
                          locationState.currentCampus ?? AppConfig.campuses.first;
                      _switchCampus(targetCampus);
                    },
                  ),

                // Mock Location Anti-cheat Banner
                if (locationState.isMockLocation)
                  MockLocationBanner(
                    onDisableSimulation: () {
                      ref.read(locationProvider.notifier).resumeRealGps();
                    },
                  ),
              ],
            ),
          ),

          // 6. Floating Control Buttons (Recenter & Dev Teleport Sheet)
          Positioned(
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Quick Switch Campus button
                FloatingActionButton.small(
                  heroTag: 'switch_campus',
                  onPressed: () => _showCampusPicker(context),
                  backgroundColor: GameColors.surface,
                  foregroundColor: Colors.white,
                  tooltip: 'Đổi cơ sở DTU',
                  child: const Icon(Icons.swap_horiz_rounded),
                ),
                const SizedBox(height: 10),

                // Developer / Tester GPS simulator button
                FloatingActionButton.small(
                  heroTag: 'dev_simulator',
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: Colors.transparent,
                      isScrollControlled: true,
                      builder: (ctx) => const DebugLocationSheet(),
                    );
                  },
                  backgroundColor: GameColors.surface,
                  foregroundColor: GameColors.dtuSecondary,
                  tooltip: 'Giả lập vị trí khuôn viên DTU',
                  child: const Icon(Icons.tune_rounded),
                ),
                const SizedBox(height: 10),

                // Center Map on User Position
                FloatingActionButton(
                  heroTag: 'recenter_map',
                  onPressed: () {
                    _mapController.move(userPos, 18.0);
                  },
                  backgroundColor: GameColors.dtuPrimary,
                  foregroundColor: Colors.white,
                  tooltip: 'Định vị của bạn',
                  child: const Icon(Icons.my_location_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(int catches, DtuCampus? campus, bool isOutOfCampus) {
    return GestureDetector(
      onTap: () => _showCampusPicker(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: GameColors.surface.withOpacity(0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isOutOfCampus
                ? GameColors.warningRed.withOpacity(0.5)
                : Colors.white10,
          ),
          boxShadow: const [
            BoxShadow(
                color: Colors.black38, blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isOutOfCampus
                    ? GameColors.warningRed.withOpacity(0.2)
                    : GameColors.dtuPrimary.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.location_on_rounded,
                color: isOutOfCampus
                    ? GameColors.warningRed
                    : GameColors.dtuPrimary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          campus != null
                              ? 'Bắt Cò DTU • ${campus.shortName}'
                              : 'Bắt Cò DTU',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          color: Colors.white60, size: 16),
                    ],
                  ),
                  Text(
                    campus != null ? campus.address : 'Nhấn để đổi cơ sở',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: GameColors.dtuSecondary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: GameColors.dtuSecondary.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.military_tech_rounded,
                    color: GameColors.dtuSecondary, size: 16),
                const SizedBox(width: 4),
                Text(
                  '$catches',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Nút Đăng Xuất trên Map
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _confirmSignOut(context),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Colors.white70,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  void _confirmSignOut(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GameColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.logout_rounded, color: GameColors.warningRed),
            SizedBox(width: 8),
            Text(
              'Đăng xuất',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ],
        ),
        content: const Text(
          'Bạn có chắc chắn muốn đăng xuất tài khoản sinh viên DTU khỏi ứng dụng?',
          style: TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.warningRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authProvider.notifier).signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text(
              'Đăng Xuất',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserAvatarMarker() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GameColors.radarPulse.withOpacity(0.25),
          ),
        ),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GameColors.dtuPrimary,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(
            Icons.person_rounded,
            color: Colors.white,
            size: 16,
          ),
        ),
      ],
    );
  }
}
