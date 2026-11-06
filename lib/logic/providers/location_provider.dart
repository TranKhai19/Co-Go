import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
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
  final bool isGpsServiceDisabled;
  final bool isPermissionDeniedForever;
  final bool isSimulatedByAdmin;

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
    this.isGpsServiceDisabled = false,
    this.isPermissionDeniedForever = false,
    this.isSimulatedByAdmin = false,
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
    bool? isGpsServiceDisabled,
    bool? isPermissionDeniedForever,
    bool? isSimulatedByAdmin,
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
      isGpsServiceDisabled:
          isGpsServiceDisabled ?? this.isGpsServiceDisabled,
      isPermissionDeniedForever:
          isPermissionDeniedForever ?? this.isPermissionDeniedForever,
      isSimulatedByAdmin: isSimulatedByAdmin ?? this.isSimulatedByAdmin,
    );
  }
}

class LocationNotifier extends StateNotifier<LocationState>
    with WidgetsBindingObserver {
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;
  ServiceStatus? _lastServiceStatus;
  bool _isInitializing = false;

  LocationNotifier()
      : super(LocationState(
          currentPosition: AppConfig.campusQuangTrung,
          currentCampus: AppConfig.campuses.first,
          hasRealGpsFix: false,
          isOutOfCampus: true, // Mặc định là ngoài trường cho đến khi có GPS thực tế
          isLoading: true,
        )) {
    WidgetsBinding.instance.addObserver(this);
    _listenToServiceStatus();
    _initLocation();
  }

  void _listenToServiceStatus() {
    if (!kIsWeb) {
      try {
        _serviceStatusSubscription =
            Geolocator.getServiceStatusStream().listen((status) {
          debugPrint('[LocationNotifier] Service status changed: $status');
          _lastServiceStatus = status;

          if (status == ServiceStatus.enabled) {
            // Khi thiết bị bật GPS -> Tự động kích hoạt lại lấy vị trí ngay lập tức
            state = state.copyWith(
              isGpsServiceDisabled: false,
              errorMessage: null,
            );
            _isInitializing = false;
            _initLocation();
          } else if (status == ServiceStatus.disabled) {
            state = state.copyWith(
              hasRealGpsFix: false,
              isOutOfCampus: true,
              isGpsServiceDisabled: true,
              errorMessage: 'Dịch vụ định vị (GPS) trên thiết bị đang tắt.',
            );
          }
        });
      } catch (e) {
        debugPrint('[LocationNotifier] Error listening to service status: $e');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      debugPrint('[LocationNotifier] App resumed, re-evaluating GPS...');
      _isInitializing = false;
      _initLocation();
    }
  }

  /// Khởi tạo và liên tục theo dõi vị trí GPS từ phần cứng thiết bị (Web & Mobile Native)
  Future<void> _initLocation() async {
    // Nếu Admin đang bật chế độ mô phỏng vị trí kiểm thử, không tự ghi đè
    if (state.isSimulatedByAdmin) return;
    if (_isInitializing) {
      debugPrint('[LocationNotifier] _initLocation already in progress, skipping duplicate call.');
      return;
    }
    _isInitializing = true;

    try {
      state = state.copyWith(
        isLoading: true,
        errorMessage: null,
        isGpsServiceDisabled: false,
        isPermissionDeniedForever: false,
        isOutOfCampus: !state.hasRealGpsFix ? true : state.isOutOfCampus,
      );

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
            isGpsServiceDisabled: true,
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

      if (permission == LocationPermission.denied && !kIsWeb) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          errorMessage: 'Vui lòng cho phép quyền truy cập vị trí GPS để xác định khuôn viên trường.',
        );
        return;
      }

      if (permission == LocationPermission.deniedForever && !kIsWeb) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          isPermissionDeniedForever: true,
          errorMessage: 'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị.',
        );
        return;
      }

      // 3. Lấy ngay vị trí đã biết gần nhất để UI có fix tức thì (Mobile Native)
      if (!kIsWeb) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null) {
            debugPrint('[LocationNotifier] Instant Last Known GPS: ${lastKnown.latitude}, ${lastKnown.longitude}');
            _updatePosition(lastKnown, isRealFix: true);
          }
        } catch (e) {
          debugPrint('[LocationNotifier] Last known position not available: $e');
        }
      }

      // 4. Cấu hình LocationSettings cho Stream liên tục
      // TUYỆT ĐỐI KHÔNG ĐẶT timeLimit trên getPositionStream vì khi timeLimit kích hoạt,
      // Dart stream sẽ ném TimeoutException và ĐÓNG VĨNH VIỄN stream định vị!
      late final LocationSettings streamSettings;
      if (kIsWeb) {
        streamSettings = const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 1,
        );
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        streamSettings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1,
          intervalDuration: const Duration(seconds: 1),
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        streamSettings = AppleSettings(
          accuracy: LocationAccuracy.high,
          activityType: ActivityType.fitness,
          distanceFilter: 1,
          pauseLocationUpdatesAutomatically: false,
        );
      } else {
        streamSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1,
        );
      }

      // 5. Khởi tạo Stream GPS liên tục theo thời gian thực từ phần cứng thiết bị
      await _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: streamSettings,
      ).listen(
        (pos) {
          debugPrint('[LocationNotifier] Realtime GPS Stream: ${pos.latitude}, ${pos.longitude}');
          _updatePosition(pos, isRealFix: true);
        },
        onError: (err) {
          debugPrint('[LocationNotifier] GPS Stream non-fatal error: $err');
          // Nếu trên Android bị từ chối High do user chỉ cấp Approximate (Coarse), fallback sang medium
          if (defaultTargetPlatform == TargetPlatform.android &&
              err.toString().toLowerCase().contains('permission')) {
            _fallbackToMediumStream();
          }
        },
        cancelOnError: false,
      );

      // 6. Truy vấn lấy ngay vị trí hiện tại (Fresh GPS Fix) với thời gian chờ hợp lý (15s)
      try {
        final currentPos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
        debugPrint('[LocationNotifier] Fresh GPS Fix: ${currentPos.latitude}, ${currentPos.longitude}');
        _updatePosition(currentPos, isRealFix: true);
      } catch (e) {
        debugPrint('[LocationNotifier] High accuracy getCurrentPosition error ($e), trying balanced...');
        if (!state.hasRealGpsFix) {
          try {
            final fastPos = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.medium,
                timeLimit: Duration(seconds: 10),
              ),
            );
            debugPrint('[LocationNotifier] Balanced/Low GPS Fix: ${fastPos.latitude}, ${fastPos.longitude}');
            _updatePosition(fastPos, isRealFix: true);
          } catch (e2) {
            debugPrint('[LocationNotifier] Low fallback notice: $e2');
            if (!state.hasRealGpsFix) {
              state = state.copyWith(
                isLoading: false,
                errorMessage: 'Đang đợi tín hiệu định vị GPS... Vui lòng ra nơi thoáng hoặc bấm "Thử lại".',
              );
            }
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
    } finally {
      _isInitializing = false;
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
      isSimulatedByAdmin: false,
      errorMessage: null,
    );
  }

  /// Bắt buộc làm mới vị trí GPS ngay lập tức (khi người dùng bấm nút Định vị hoặc Thử lại)
  Future<void> refreshLocation() async {
    state = state.copyWith(
      isSimulatedByAdmin: false,
      isLoading: true,
      errorMessage: null,
    );
    _isInitializing = false;
    await _initLocation();
  }

  /// Kích hoạt trực tiếp từ thao tác chạm (User Gesture) của người dùng.
  /// Trên Web (Safari iOS & Chrome Android), việc gọi từ nút bấm là bắt buộc
  /// để trình duyệt không chặn pop-up xin quyền vị trí native.
  Future<bool> requestPermissionAndStart() async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      isSimulatedByAdmin: false,
    );
    _isInitializing = false;

    try {
      // 1. Kiểm tra dịch vụ định vị phần cứng (Mobile Native)
      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isGpsServiceDisabled: true,
            errorMessage: 'Dịch vụ định vị (GPS) trên thiết bị đang tắt.',
          );
          await Geolocator.openLocationSettings();
          return false;
        }
      }

      // 2. Yêu cầu cấp quyền vị trí
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isPermissionDeniedForever: true,
          errorMessage: 'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị / trình duyệt.',
        );
        return false;
      }

      if (permission == LocationPermission.denied && !kIsWeb) {
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          errorMessage: 'Bạn chưa cấp quyền vị trí. Vui lòng bấm cho phép để bắt Cò.',
        );
        return false;
      }

      // 3. Khởi tạo và kết nối luồng GPS ngay lập tức
      await _initLocation();
      return state.hasRealGpsFix;
    } catch (e) {
      debugPrint('[LocationNotifier] requestPermissionAndStart error: $e');
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Lỗi kích hoạt GPS: $e',
      );
      return false;
    }
  }

  /// Hỗ trợ Admin kiểm thử tính năng tại cơ sở khi ở văn phòng hoặc đang cấu hình
  void adminSimulateCampusLocation(String campusId) {
    final campus = AppConfig.campuses.firstWhere(
      (c) => c.id == campusId,
      orElse: () => AppConfig.campuses.first,
    );
    state = state.copyWith(
      currentPosition: campus.center,
      currentCampus: campus,
      hasRealGpsFix: true,
      isMockLocation: false,
      isOutOfCampus: false,
      distanceToCampusCenter: 0.0,
      isLoading: false,
      isSimulatedByAdmin: true,
      errorMessage: null,
    );
  }

  /// Mô phỏng vị trí GPS tại tọa độ tùy chọn (Admin Test / Teleport)
  void adminSimulateLocation(LatLng position) {
    final campus = GeoUtils.getNearestCampus(position);
    final isInside = GeoUtils.isWithinDTUCampus(position);
    state = state.copyWith(
      currentPosition: position,
      currentCampus: campus,
      hasRealGpsFix: true,
      isMockLocation: false,
      isOutOfCampus: !isInside,
      distanceToCampusCenter: GeoUtils.distanceMeters(position, campus.center),
      isLoading: false,
      isSimulatedByAdmin: true,
      errorMessage: null,
    );
  }

  void _fallbackToMediumStream() {
    try {
      _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 1,
        ),
      ).listen(
        (pos) {
          debugPrint('[LocationNotifier] Fallback Medium GPS Stream: ${pos.latitude}, ${pos.longitude}');
          _updatePosition(pos, isRealFix: true);
        },
        onError: (e) => debugPrint('[LocationNotifier] Fallback stream error: $e'),
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('[LocationNotifier] Error creating medium stream: $e');
    }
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
    _isPaused = false;
    debugPrint('[LocationNotifier] GPS stream resumed/checked.');
    if (_positionSubscription == null || !state.hasRealGpsFix) {
      _isInitializing = false;
      _initLocation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _serviceStatusSubscription?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, LocationState>((ref) {
  return LocationNotifier();
});
