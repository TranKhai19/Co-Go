import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/geo_utils.dart';
import 'game_controller.dart';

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
  final GameController _gameController = GameController();
  LocationNotifier()
      : super(LocationState(
          currentPosition: AppConfig.campuses.first.center,
          currentCampus: AppConfig.campuses.first,
          isLoading: true,
        )) {
    _initLocation();
  }

  Future<void> _initLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Fallback to campus center if GPS is disabled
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

      // Initial position
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      _updatePosition(pos);

      // Position Stream
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 2,
        ),
      ).listen(
        _updatePosition,
        onError: (err) {
          debugPrint('[LocationNotifier] Stream error: $err');
        },
      );
    } catch (e) {
      debugPrint('[LocationNotifier] Error initializing GPS: $e');
      _setCampusFallback('Không thể lấy vị trí GPS hiện tại.');
    }
  }

  void _updatePosition(Position pos) {
    if (state.isSimulated) return; // Do not overwrite if tester forced a simulation

    final latLng = LatLng(pos.latitude, pos.longitude);
    
    // === TÍCH HỢP ANTI-CHEAT (US-SEC-05) ===
    // Giả sử tạm thời dùng 'default_user' hoặc lấy ID thực tế từ Auth Provider của game
    String userId = 'user_test_01'; 
    bool isCheating = _gameController.processNewLocation(userId, pos.latitude, pos.longitude);

    if (isCheating) {
      debugPrint('[AntiCheat] Phát hiện gian lận di chuyển tức thời (Teleportation)!');
      // Nếu gian lận, bạn có thể cập nhật trạng thái lỗi hoặc thông báo lên UI ngay tại đây
    }
    // ======================================

    final nearestCampus = GeoUtils.getNearestCampus(latLng);
    final distToCenter = GeoUtils.distanceMeters(latLng, nearestCampus.center);
    final outOfCampus = distToCenter > nearestCampus.radiusMeters;

    state = state.copyWith(
      currentPosition: latLng,
      currentCampus: nearestCampus,
      isMockLocation: pos.isMocked,
      isOutOfCampus: outOfCampus,
      distanceToCampusCenter: distToCenter,
      isLoading: false,
      isSimulated: false,
      // Nếu bị khóa bắt Cò do gian lận, có thể truyền thông báo lỗi để hiển thị ra màn hình
      errorMessage: isCheating ? 'Phát hiện di chuyển bất thường! Bị khóa tính năng bắt Cò trong 5 phút.' : null,
    );
  }

  void _setCampusFallback(String reason) {
    // Default gracefully to 03 Quang Trung for smooth emulator / desktop testing
    final defaultCampus = AppConfig.campuses.first;
    state = state.copyWith(
      currentPosition: defaultCampus.center,
      currentCampus: defaultCampus,
      isMockLocation: false,
      isOutOfCampus: false,
      distanceToCampusCenter: 0.0,
      isLoading: false,
      isSimulated: true,
      errorMessage: '$reason (Đang dùng vị trí mẫu tại ${defaultCampus.name})',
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
    state = state.copyWith(isSimulated: false, isLoading: true);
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
