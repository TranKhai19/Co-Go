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
  final bool hasRealGpsFix;
  final bool isMockLocation;
  final bool isOutOfCampus;
  final double distanceToCampusCenter;
  final bool isLoading;
  final String? errorMessage;

  const LocationState({
    required this.currentPosition,
    this.currentCampus,
    this.hasRealGpsFix = false,
    this.isMockLocation = false,
    // MẶC ĐỊNH LÀ NGOÀI TRƯỜNG (true) để tuyệt đối không tự động coi người dùng ở trong trường khi chưa có GPS thật
    this.isOutOfCampus = true,
    this.distanceToCampusCenter = 0.0,
    this.isLoading = false,
    this.errorMessage,
  });

  /// Alias for currentCampus
  DtuCampus? get nearestCampus => currentCampus;

  LocationState copyWith({
    LatLng? currentPosition,
    DtuCampus? currentCampus,
    bool? hasRealGpsFix,
    bool? isMockLocation,
    bool? isOutOfCampus,
    double? distanceToCampusCenter,
    bool? isLoading,
    String? errorMessage,
  }) {
    return LocationState(
      currentPosition: currentPosition ?? this.currentPosition,
      currentCampus: currentCampus ?? this.currentCampus,
      hasRealGpsFix: hasRealGpsFix ?? this.hasRealGpsFix,
      isMockLocation: isMockLocation ?? this.isMockLocation,
      isOutOfCampus: isOutOfCampus ?? this.isOutOfCampus,
      distanceToCampusCenter:
          distanceToCampusCenter ?? this.distanceToCampusCenter,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class LocationNotifier extends StateNotifier<LocationState> {
  StreamSubscription<Position>? _positionSubscription;

  LocationNotifier()
      : super(LocationState(
          currentPosition: AppConfig.campusQuangTrung,
          currentCampus: AppConfig.campuses.first,
          hasRealGpsFix: false,
          isOutOfCampus: true, // Mặc định là ngoài trường cho đến khi có GPS thực tế
          isLoading: true,
        )) {
    _initLocation();
  }

  /// Khởi tạo và liên tục theo dõi vị trí GPS từ phần cứng thiết bị (Web & Mobile Native)
  Future<void> _initLocation() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      isOutOfCampus: !state.hasRealGpsFix ? true : state.isOutOfCampus,
    );

    try {
      // 1. Kiểm tra dịch vụ định vị (Chỉ chạy trên Mobile, Web do trình duyệt quản lý)
      if (!kIsWeb) {
        bool serviceEnabled = false;
        try {
          serviceEnabled = await Geolocator.isLocationServiceEnabled();
        } catch (e) {
          debugPrint('[LocationNotifier] Check service error: $e');
        }

        if (!serviceEnabled) {
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            errorMessage: 'Dịch vụ định vị (GPS) trên thiết bị đang tắt.',
          );
          return;
        }
      }

      // 2. Kiểm tra và yêu cầu quyền vị trí (An toàn cho cả Safari Web, Chrome Web & Mobile)
      LocationPermission permission = LocationPermission.denied;
      try {
        permission = await Geolocator.checkPermission();
      } catch (e) {
        debugPrint('[LocationNotifier] checkPermission error: $e');
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        try {
          permission = await Geolocator.requestPermission();
        } catch (e) {
          debugPrint('[LocationNotifier] requestPermission error: $e');
        }
      }

      if (permission == LocationPermission.denied) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          errorMessage: 'Vui lòng cho phép quyền truy cập vị trí GPS để xác định khuôn viên trường.',
        );
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          errorMessage: 'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt trình duyệt/thiết bị.',
        );
        return;
      }

      // 3. Cấu hình LocationSettings tối ưu cho từng nền tảng
      late LocationSettings locationSettings;
      if (kIsWeb) {
        // Trên Web: Cung cấp thời gian tối ưu cho trình duyệt
        locationSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1, // Nhận cập nhật chuyển động mỗi 1m
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        locationSettings = AppleSettings(
          accuracy: LocationAccuracy.best,
          activityType: ActivityType.fitness,
          distanceFilter: 1,
          pauseLocationUpdatesAutomatically: false,
        );
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        locationSettings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1,
          intervalDuration: const Duration(seconds: 1),
        );
      } else {
        locationSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1,
        );
      }

      // 4. Lấy vị trí đã biết gần nhất để hiển thị ngay lập tức (Chỉ Mobile Native)
      if (!kIsWeb) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null) {
            debugPrint('[LocationNotifier] Last known GPS: ${lastKnown.latitude}, ${lastKnown.longitude}');
            _updatePosition(lastKnown, isRealFix: true);
          }
        } catch (e) {
          debugPrint('[LocationNotifier] Last known position not available: $e');
        }
      }

      // 5. Khởi tạo Stream GPS liên tục theo thời gian thực từ thiết bị
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: locationSettings,
      ).listen(
        (pos) {
          debugPrint('[LocationNotifier] Realtime GPS Stream: ${pos.latitude}, ${pos.longitude}');
          _updatePosition(pos, isRealFix: true);
        },
        onError: (err) {
          debugPrint('[LocationNotifier] GPS Stream error: $err');
          if (!state.hasRealGpsFix) {
            state = state.copyWith(
              isLoading: false,
              hasRealGpsFix: false,
              isOutOfCampus: true,
              errorMessage: 'Lỗi nhận tín hiệu GPS: $err',
            );
          }
        },
      );

      // 6. Truy vấn ngay vị trí phần cứng mới nhất (Fresh GPS Fix)
      // Trên Web cho phép 20 giây để người dùng bấm "Cho phép" trên popup trình duyệt
      final timeoutDuration = kIsWeb ? const Duration(seconds: 20) : const Duration(seconds: 6);
      try {
        final currentPos = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        ).timeout(timeoutDuration);
        debugPrint('[LocationNotifier] Fresh GPS Fix: ${currentPos.latitude}, ${currentPos.longitude}');
        _updatePosition(currentPos, isRealFix: true);
      } catch (e) {
        debugPrint('[LocationNotifier] High-accuracy timeout/error: $e. Đang thử chế độ Low-accuracy...');
        try {
          final fastPos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
          ).timeout(const Duration(seconds: 8));
          _updatePosition(fastPos, isRealFix: true);
        } catch (e2) {
          debugPrint('[LocationNotifier] Low-accuracy also failed: $e2');
          if (!state.hasRealGpsFix) {
            state = state.copyWith(
              isLoading: false,
              hasRealGpsFix: false,
              isOutOfCampus: true,
              errorMessage: 'Đang chờ nhận tín hiệu vệ tinh GPS từ thiết bị...',
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[LocationNotifier] Error initializing GPS: $e');
      if (!state.hasRealGpsFix) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          errorMessage: 'Không thể kết nối GPS: $e',
        );
      }
    }
  }

  /// Cập nhật tọa độ thực tế nhận được từ phần cứng thiết bị
  void _updatePosition(Position pos, {required bool isRealFix}) {
    final latLng = LatLng(pos.latitude, pos.longitude);
    final nearestCampus = GeoUtils.getNearestCampus(latLng);
    final isInside = GeoUtils.isWithinCampus(
      latLng,
      nearestCampus,
      toleranceMeters: AppConfig.maxOutOfCampusToleranceMeters,
    );
    final distToBoundary = GeoUtils.distanceToCampusBoundary(latLng, nearestCampus);
    final outOfCampus = !isInside;

    debugPrint(
        '[LocationNotifier] REAL GPS: $latLng -> ${nearestCampus.name} (distToBoundary: ${distToBoundary.toStringAsFixed(1)}m, outOfCampus: $outOfCampus)');

    // Chỉ kiểm tra mock location ở môi trường Release trên điện thoại thật
    final bool isMock = kReleaseMode ? pos.isMocked : false;

    state = state.copyWith(
      currentPosition: latLng,
      currentCampus: nearestCampus,
      hasRealGpsFix: isRealFix,
      isMockLocation: isMock,
      isOutOfCampus: outOfCampus,
      distanceToCampusCenter: distToBoundary,
      isLoading: false,
      errorMessage: null,
    );
  }

  /// Bắt buộc làm mới vị trí GPS ngay lập tức (khi người dùng bấm nút Định vị)
  Future<void> refreshLocation() async {
    await _initLocation();
  }

  bool _isPaused = false;
  bool get isTrackingPaused => _isPaused;

  /// Tạm dừng stream GPS để tiết kiệm pin khi rời màn hình bản đồ
  void pauseLocation() {
    if (_isPaused) return;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _isPaused = true;
    debugPrint('[LocationNotifier] GPS stream paused to conserve battery.');
  }

  /// Tiếp tục cập nhật vị trí khi quay lại màn hình bản đồ
  void resumeLocation() {
    if (!_isPaused) return;
    _isPaused = false;
    debugPrint('[LocationNotifier] GPS stream resumed.');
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
