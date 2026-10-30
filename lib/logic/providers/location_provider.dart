import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/geo_utils.dart';

class LocationState {
  final LatLng currentPosition;
  final DtuCampus? currentCampus;
  final bool isMockLocation;
  final bool isOutOfCampus;
  final double distanceToCampusCenter;
  final bool isLoading;
  final String? errorMessage;
  final bool isSimulated;

  const LocationState({
    required this.currentPosition,
    this.currentCampus,
    this.isMockLocation = false,
    this.isOutOfCampus = false,
    this.distanceToCampusCenter = 0.0,
    this.isLoading = false,
    this.errorMessage,
    this.isSimulated = false,
  });

  /// Alias for currentCampus
  DtuCampus? get nearestCampus => currentCampus;

  LocationState copyWith({
    LatLng? currentPosition,
    DtuCampus? currentCampus,
    bool? isMockLocation,
    bool? isOutOfCampus,
    double? distanceToCampusCenter,
    bool? isLoading,
    String? errorMessage,
    bool? isSimulated,
  }) {
    return LocationState(
      currentPosition: currentPosition ?? this.currentPosition,
      currentCampus: currentCampus ?? this.currentCampus,
      isMockLocation: isMockLocation ?? this.isMockLocation,
      isOutOfCampus: isOutOfCampus ?? this.isOutOfCampus,
      distanceToCampusCenter:
          distanceToCampusCenter ?? this.distanceToCampusCenter,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isSimulated: isSimulated ?? this.isSimulated,
    );
  }
}

class LocationNotifier extends StateNotifier<LocationState> {
  StreamSubscription<Position>? _positionSubscription;

  LocationNotifier()
      : super(LocationState(
          currentPosition: AppConfig.campusQuangTrung,
          currentCampus: AppConfig.campuses.first,
          isLoading: true,
        )) {
    _initLocation();
  }

  Future<void> _initLocation() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _setCampusFallback('Dịch vụ định vị (GPS) đang tắt.');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _setCampusFallback('Quyền truy cập vị trí bị từ chối.');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _setCampusFallback('Quyền vị trí bị từ chối vĩnh viễn trong Cài đặt.');
        return;
      }

      // 1. Try last known position first for instant UI response
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          debugPrint('[LocationNotifier] Last known position: ${lastKnown.latitude}, ${lastKnown.longitude}');
          _updatePosition(lastKnown, isFromRealGps: true);
        }
      } catch (e) {
        debugPrint('[LocationNotifier] Last known position not available: $e');
      }

      // 2. Start continuous position stream with platform-optimal settings
      late LocationSettings locationSettings;
      if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        locationSettings = AppleSettings(
          accuracy: LocationAccuracy.best,
          activityType: ActivityType.fitness,
          distanceFilter: 2,
          pauseLocationUpdatesAutomatically: false,
        );
      } else {
        locationSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 2,
        );
      }

      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: locationSettings,
      ).listen(
        (pos) {
          debugPrint('[LocationNotifier] GPS stream updated: ${pos.latitude}, ${pos.longitude}');
          _updatePosition(pos, isFromRealGps: true);
        },
        onError: (err) {
          debugPrint('[LocationNotifier] Stream error: $err');
        },
      );

      // 3. Request fresh position with fast timeout fallback
      try {
        final currentPos = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        ).timeout(const Duration(seconds: 4));
        debugPrint('[LocationNotifier] Fresh GPS fix: ${currentPos.latitude}, ${currentPos.longitude}');
        _updatePosition(currentPos, isFromRealGps: true);
      } catch (e) {
        debugPrint('[LocationNotifier] High-accuracy timeout: $e. Trying fast fix...');
        try {
          final fastPos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low,
            ),
          ).timeout(const Duration(seconds: 3));
          debugPrint('[LocationNotifier] Fast GPS fix: ${fastPos.latitude}, ${fastPos.longitude}');
          _updatePosition(fastPos, isFromRealGps: true);
        } catch (e2) {
          debugPrint('[LocationNotifier] Fast GPS failed: $e2');
          if (state.isLoading) {
            _setCampusFallback('Đang dò tín hiệu GPS...');
          }
        }
      }
    } catch (e) {
      debugPrint('[LocationNotifier] Error initializing GPS: $e');
      _setCampusFallback('Không thể kết nối GPS.');
    }
  }

  void _updatePosition(Position pos, {bool isFromRealGps = false}) {
    // If developer manually simulated location, ignore stream unless resumeRealGps was called
    if (state.isSimulated && !isFromRealGps) return;

    final latLng = LatLng(pos.latitude, pos.longitude);
    final nearestCampus = GeoUtils.getNearestCampus(latLng);
    final distToCenter = GeoUtils.distanceMeters(latLng, nearestCampus.center);
    final outOfCampus = distToCenter > nearestCampus.radiusMeters;

    debugPrint(
        '[LocationNotifier] Pos updated: $latLng -> Campus: ${nearestCampus.name} (${distToCenter.toStringAsFixed(1)}m)');

    // In debug mode / simulator, CoreLocation automatically marks coordinates as mocked.
    // Only enforce pos.isMocked in Release Mode or when explicitly triggered in dev menu.
    final bool isMock = kReleaseMode ? pos.isMocked : false;

    state = state.copyWith(
      currentPosition: latLng,
      currentCampus: nearestCampus,
      isMockLocation: isMock,
      isOutOfCampus: outOfCampus,
      distanceToCampusCenter: distToCenter,
      isLoading: false,
      isSimulated: false, // Got real position, unlock simulation
      errorMessage: null,
    );
  }

  void _setCampusFallback(String reason) {
    // Default fallback to 03 Quang Trung
    final fallbackCampus = state.currentCampus ?? AppConfig.campuses.first;
    state = state.copyWith(
      currentPosition: state.currentPosition,
      currentCampus: fallbackCampus,
      isMockLocation: false,
      isOutOfCampus: false,
      distanceToCampusCenter: 0.0,
      isLoading: false,
      // Do NOT set isSimulated: true here so real GPS stream can overwrite when received!
      isSimulated: false,
      errorMessage: '$reason (${fallbackCampus.name})',
    );
  }

  /// Developer / Tester simulation helper to jump to DTU locations
  void simulateLocation(LatLng target, {bool forceMock = false}) {
    final nearestCampus = GeoUtils.getNearestCampus(target);
    final distToCenter = GeoUtils.distanceMeters(target, nearestCampus.center);
    final outOfCampus = distToCenter > nearestCampus.radiusMeters;

    state = state.copyWith(
      currentPosition: target,
      currentCampus: nearestCampus,
      isMockLocation: forceMock,
      isOutOfCampus: outOfCampus,
      distanceToCampusCenter: distToCenter,
      isSimulated: true,
      errorMessage: null,
    );
  }

  /// Resume real GPS tracking
  void resumeRealGps() {
    state = state.copyWith(
      isSimulated: false,
      isMockLocation: false,
      isLoading: true,
    );
    _initLocation();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, LocationState>((ref) {
  return LocationNotifier();
});
