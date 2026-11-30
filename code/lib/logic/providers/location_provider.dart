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

  /// Single-flight lock: tránh gọi _initLocation() chồng chéo gây lỗi
  /// `Already listening for location updates` trên iOS hoặc `PermissionRequestInProgressException`.
  Future<void>? _activeInitFuture;

  /// Bộ đếm thế hệ để hủy kết quả cũ khi có lệnh refresh/pause mới hơn.
  int _initGeneration = 0;

  bool _isPaused = false;
  bool get isTrackingPaused => _isPaused;

  bool _hasRetriedStreamRestart = false;
  DateTime _lastAutoInitAt = DateTime.fromMillisecondsSinceEpoch(0);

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
    _startOrJoinInit();
  }

  void _listenToServiceStatus() {
    if (!kIsWeb) {
      try {
        _serviceStatusSubscription =
            Geolocator.getServiceStatusStream().listen((status) {
          debugPrint('[LocationNotifier] Service status changed: $status');

          if (status == ServiceStatus.enabled) {
            final wasDisabled = state.isGpsServiceDisabled;
            if (wasDisabled) {
              state = state.copyWith(
                isGpsServiceDisabled: false,
                errorMessage: null,
              );
            }
            // Trên iOS, CLLocationManager phát `ServiceStatus.enabled` NGAY LẬP TỨC khi vừa khởi tạo.
            // Chỉ khởi động lại khi trước đó GPS bị tắt hoặc stream chưa chạy (không phá init đang chạy!).
            if (wasDisabled ||
                (!_isPaused &&
                    _positionSubscription == null &&
                    !state.hasRealGpsFix &&
                    _activeInitFuture == null)) {
              _startOrJoinInit();
            }
          } else if (status == ServiceStatus.disabled) {
            _cancelPositionStream();
            state = state.copyWith(
              isLoading: false,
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('[LocationNotifier] App resumed, checking GPS state...');
      if (_isPaused || this.state.isSimulatedByAdmin) return;

      // Khi quay lại từ Cài đặt hoặc sau khi background: chỉ khởi động lại nếu stream chưa chạy hoặc từng bị lỗi quyền/tắt GPS
      final needsRestart = _positionSubscription == null ||
          this.state.isGpsServiceDisabled ||
          this.state.isPermissionDeniedForever;
      if (needsRestart) {
        _startOrJoinInit();
      }
    }
  }

  /// Đảm bảo chỉ có duy nhất một phiên khởi tạo GPS chạy tại một thời điểm.
  /// Nếu [forceRestart] = true (người dùng bấm làm mới / bật lại), hủy thế hệ cũ và chạy mới.
  Future<void> _startOrJoinInit({
    bool forceRestart = false,
    bool openSettingsIfBlocked = false,
  }) {
    if (state.isSimulatedByAdmin && !forceRestart) {
      return Future.value();
    }

    if (!forceRestart) {
      if (_activeInitFuture != null) {
        return _activeInitFuture!;
      }
      // Tránh gọi lặp liên tục khi chuyển tab hoặc nhận nhiều sự kiện lifecycle
      if (DateTime.now().difference(_lastAutoInitAt) < const Duration(seconds: 5)) {
        return Future.value();
      }
      _lastAutoInitAt = DateTime.now();
    }

    final int generation = ++_initGeneration;
    late final Future<void> future;
    future = _initLocation(
      generation: generation,
      openSettingsIfBlocked: openSettingsIfBlocked,
    ).whenComplete(() {
      if (identical(_activeInitFuture, future)) {
        _activeInitFuture = null;
      }
    });

    _activeInitFuture = future;
    return future;
  }

  Future<void> _cancelPositionStream() async {
    final sub = _positionSubscription;
    _positionSubscription = null;
    if (sub != null) {
      try {
        await sub.cancel();
      } catch (e) {
        debugPrint('[LocationNotifier] Error cancelling position stream: $e');
      }
    }
  }

  bool _isStale(int generation) =>
      !mounted || generation != _initGeneration || _isPaused;

  bool _isPermissionError(Object err) {
    if (err is PermissionDeniedException) return true;
    final msg = err.toString().toLowerCase();
    return msg.contains('permission') ||
        msg.contains('denied') ||
        msg.contains('user denied geolocation');
  }

  /// Khởi tạo và liên tục theo dõi vị trí GPS từ phần cứng thiết bị (Web & Mobile Native)
  Future<void> _initLocation({
    required int generation,
    bool openSettingsIfBlocked = false,
  }) async {
    if (_isStale(generation) || state.isSimulatedByAdmin) return;

    try {
      state = state.copyWith(
        isLoading: true,
        errorMessage: null,
        isGpsServiceDisabled: false,
        isPermissionDeniedForever: false,
        isOutOfCampus: !state.hasRealGpsFix ? true : state.isOutOfCampus,
      );

      // 1. Kiểm tra dịch vụ định vị phần cứng (Chỉ chạy trên Mobile Native)
      if (!kIsWeb) {
        bool serviceEnabled = true;
        try {
          serviceEnabled = await Geolocator.isLocationServiceEnabled();
        } catch (e) {
          debugPrint('[LocationNotifier] Check service error (continuing): $e');
        }

        if (_isStale(generation)) return;

        if (!serviceEnabled) {
          await _cancelPositionStream();
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            isGpsServiceDisabled: true,
            errorMessage: 'Dịch vụ định vị (GPS) trên thiết bị đang tắt.',
          );
          if (openSettingsIfBlocked) {
            await Geolocator.openLocationSettings();
          }
          return;
        }
      }

      // 2. Kiểm tra và yêu cầu quyền vị trí
      if (!kIsWeb) {
        LocationPermission permission = await _resolveNativePermission();
        if (_isStale(generation)) return;

        if (permission == LocationPermission.denied) {
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            errorMessage:
                'Vui lòng cho phép quyền truy cập vị trí GPS để xác định khuôn viên trường.',
          );
          return;
        }

        if (permission == LocationPermission.deniedForever) {
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            isPermissionDeniedForever: true,
            errorMessage:
                'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị.',
          );
          if (openSettingsIfBlocked) {
            await Geolocator.openAppSettings();
          }
          return;
        }
      } else {
        // Trên Web: chỉ kiểm tra trạng thái quyền, KHÔNG gọi Geolocator.requestPermission()
        // vì geolocator_web trả về `deniedForever` cho mọi lỗi (kể cả timeout/unavailable).
        // Thay vào đó để getPositionStream / getCurrentPosition tự kích hoạt prompt native.
        try {
          final webPerm = await Geolocator.checkPermission();
          debugPrint('[LocationNotifier] Web permission status: $webPerm');
          if (webPerm == LocationPermission.deniedForever) {
            // Vẫn thử lấy vị trí 1 lần ở bước dưới để xác thực (Safari/WebView đôi khi báo stale)
            debugPrint(
                '[LocationNotifier] Web Permissions API reported deniedForever, verifying via geolocation API...');
          }
        } catch (e) {
          debugPrint('[LocationNotifier] Web checkPermission ignored: $e');
        }
      }

      if (_isStale(generation)) return;

      // 3. Lấy ngay vị trí đã biết gần nhất để UI có fix tức thì (Mobile Native)
      if (!kIsWeb) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (_isStale(generation)) return;
          if (lastKnown != null) {
            debugPrint(
                '[LocationNotifier] Instant Last Known GPS: ${lastKnown.latitude}, ${lastKnown.longitude}');
            _updatePosition(lastKnown, isRealFix: true);
          }
        } catch (e) {
          debugPrint('[LocationNotifier] Last known position not available: $e');
        }
      }

      if (_isStale(generation)) return;

      // 4. Hủy sạch stream cũ TRƯỚC KHI tạo stream mới (tránh lỗi Already listening trên iOS)
      await _cancelPositionStream();
      if (_isStale(generation)) return;

      _hasRetriedStreamRestart = false;
      _startPositionStream(generation);

      // 5. Chỉ gọi getCurrentPosition một lần nếu chưa có fix từ lastKnown/stream
      // (tránh tranh chấp CLLocationManager trên iOS/macOS và spam TimeoutException trong nhà)
      if (!state.hasRealGpsFix) {
        await _fetchImmediatePosition(generation);
      } else if (state.isLoading) {
        state = state.copyWith(isLoading: false, errorMessage: null);
      }
    } catch (e) {
      debugPrint('[LocationNotifier] Error initializing GPS: $e');
      if (!_isStale(generation) && !state.hasRealGpsFix) {
        final isPerm = _isPermissionError(e);
        state = state.copyWith(
          isLoading: false,
          hasRealGpsFix: false,
          isOutOfCampus: true,
          isPermissionDeniedForever: isPerm,
          errorMessage: isPerm
              ? 'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị / trình duyệt.'
              : 'Không thể kết nối GPS: $e',
        );
      }
    }
  }

  /// Kiểm tra và xin quyền an toàn trên Mobile Native (iOS / Android / macOS).
  /// Xử lý tốt trường hợp `PermissionRequestInProgressException` và trường hợp đã cấp quyền trước đó.
  Future<LocationPermission> _resolveNativePermission() async {
    LocationPermission permission = LocationPermission.denied;
    try {
      permission = await Geolocator.checkPermission();
    } catch (e) {
      debugPrint('[LocationNotifier] checkPermission error: $e');
    }

    // Đã có quyền trước đó -> trả về ngay lập tức, không gọi requestPermission()
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      return permission;
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      try {
        permission = await Geolocator.requestPermission();
      } on PermissionRequestInProgressException {
        debugPrint(
            '[LocationNotifier] Permission request already in progress, re-checking...');
        await Future<void>.delayed(const Duration(milliseconds: 500));
        try {
          permission = await Geolocator.checkPermission();
        } catch (e) {
          debugPrint('[LocationNotifier] Re-check permission error: $e');
        }
      } catch (e) {
        debugPrint('[LocationNotifier] requestPermission error: $e');
        // Thử check lại quyền hiện tại phòng khi thực tế đã được cấp trước đó
        try {
          permission = await Geolocator.checkPermission();
        } catch (_) {}
      }
    }

    return permission;
  }

  LocationSettings _buildStreamSettings({bool lowAccuracyFallback = false}) {
    if (kIsWeb) {
      return LocationSettings(
        accuracy:
            lowAccuracyFallback ? LocationAccuracy.low : LocationAccuracy.medium,
        distanceFilter: 0,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy:
            lowAccuracyFallback ? LocationAccuracy.medium : LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 2),
        forceLocationManager: lowAccuracyFallback,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return AppleSettings(
        accuracy:
            lowAccuracyFallback ? LocationAccuracy.medium : LocationAccuracy.best,
        activityType: ActivityType.other,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return LocationSettings(
      accuracy:
          lowAccuracyFallback ? LocationAccuracy.medium : LocationAccuracy.high,
      distanceFilter: 0,
    );
  }

  void _startPositionStream(int generation, {bool lowAccuracyFallback = false}) {
    if (_isStale(generation)) return;

    final streamSettings =
        _buildStreamSettings(lowAccuracyFallback: lowAccuracyFallback);

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: streamSettings,
    ).listen(
      (pos) {
        if (_isStale(generation) || state.isSimulatedByAdmin) return;
        debugPrint(
            '[LocationNotifier] Realtime GPS Stream: ${pos.latitude}, ${pos.longitude} (acc: ${pos.accuracy.toStringAsFixed(1)}m)');
        _updatePosition(pos, isRealFix: true);
      },
      onError: (Object err) async {
        debugPrint('[LocationNotifier] GPS Stream error: $err');
        if (_isStale(generation)) return;

        final errStr = err.toString().toLowerCase();

        // Trên iOS: nếu stream cũ chưa kịp đóng hoàn toàn -> hủy và mở lại 1 lần
        if (errStr.contains('already listening') && !_hasRetriedStreamRestart) {
          _hasRetriedStreamRestart = true;
          await _cancelPositionStream();
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (!_isStale(generation)) {
            _startPositionStream(generation,
                lowAccuracyFallback: lowAccuracyFallback);
          }
          return;
        }

        // Quyền bị từ chối thực sự (đặc biệt trên Web)
        if (_isPermissionError(err)) {
          if (defaultTargetPlatform == TargetPlatform.android &&
              !lowAccuracyFallback) {
            // Android 12+: user chỉ cấp Approximate (Coarse) location -> fallback medium
            await _cancelPositionStream();
            if (!_isStale(generation)) {
              _startPositionStream(generation, lowAccuracyFallback: true);
            }
            return;
          }
          await _cancelPositionStream();
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            isPermissionDeniedForever: true,
            errorMessage:
                'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị / trình duyệt.',
          );
          return;
        }

        // Trên Android nếu FusedLocationProvider lỗi -> fallback LocationManager
        if (!kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            !lowAccuracyFallback) {
          await _cancelPositionStream();
          if (!_isStale(generation)) {
            _startPositionStream(generation, lowAccuracyFallback: true);
          }
        }
      },
      cancelOnError: false,
    );
  }

  Future<void> _fetchImmediatePosition(int generation) async {
    if (_isStale(generation) || state.hasRealGpsFix) return;

    // Bước 1: Dùng độ chính xác medium (khóa vị trí nhanh trong nhà/Wi-Fi),
    // sau đó _startPositionStream chạy nền sẽ tự nâng cấp lên độ chính xác cao.
    try {
      final LocationSettings firstSettings;
      if (kIsWeb) {
        firstSettings = const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        );
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        firstSettings = AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 5),
        );
      } else {
        firstSettings = const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 5),
        );
      }

      final currentPos =
          await Geolocator.getCurrentPosition(locationSettings: firstSettings);
      if (_isStale(generation) || state.isSimulatedByAdmin) return;

      debugPrint(
          '[LocationNotifier] Fresh GPS Fix: ${currentPos.latitude}, ${currentPos.longitude}');
      _updatePosition(currentPos, isRealFix: true);
      return;
    } on TimeoutException {
      // Timeout trong nhà là bình thường; stream nền vẫn đang lắng nghe tiếp
      if (_isStale(generation)) return;
    } catch (e) {
      debugPrint('[LocationNotifier] Primary getCurrentPosition error: $e');
      if (_isStale(generation)) return;

      if (_isPermissionError(e)) {
        if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
          state = state.copyWith(
            isLoading: false,
            hasRealGpsFix: false,
            isOutOfCampus: true,
            isPermissionDeniedForever: true,
            errorMessage:
                'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị / trình duyệt.',
          );
          return;
        }
      }
    }

    // Nếu stream đã kịp cập nhật trong lúc chờ -> hoàn tất luôn!
    if (_isStale(generation) || state.hasRealGpsFix) {
      if (!_isStale(generation) && state.isLoading) {
        state = state.copyWith(isLoading: false, errorMessage: null);
      }
      return;
    }

    // Bước 2: Fallback sang độ chính xác thấp (nhanh hơn trong nhà & trên Android không có Play Services)
    try {
      final LocationSettings fallbackSettings;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        fallbackSettings = AndroidSettings(
          accuracy: LocationAccuracy.low,
          forceLocationManager: true,
          timeLimit: const Duration(seconds: 5),
        );
      } else {
        fallbackSettings = const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        );
      }

      final fastPos =
          await Geolocator.getCurrentPosition(locationSettings: fallbackSettings);
      if (_isStale(generation) || state.isSimulatedByAdmin) return;

      debugPrint(
          '[LocationNotifier] Fallback GPS Fix: ${fastPos.latitude}, ${fastPos.longitude}');
      _updatePosition(fastPos, isRealFix: true);
    } on TimeoutException {
      if (_isStale(generation)) return;
      if (!state.hasRealGpsFix) {
        state = state.copyWith(
          isLoading: false,
          errorMessage:
              'Đang đợi tín hiệu định vị GPS... Vui lòng ra nơi thoáng hoặc bấm "Thử lại".',
        );
      } else if (state.isLoading) {
        state = state.copyWith(isLoading: false, errorMessage: null);
      }
    } catch (e2) {
      debugPrint('[LocationNotifier] Fallback getCurrentPosition error: $e2');
      if (_isStale(generation)) return;

      if (!state.hasRealGpsFix) {
        final isPerm = _isPermissionError(e2);
        state = state.copyWith(
          isLoading: false,
          isPermissionDeniedForever: isPerm,
          errorMessage: isPerm
              ? 'Quyền vị trí bị chặn. Vui lòng cấp quyền trong Cài đặt thiết bị / trình duyệt.'
              : 'Đang đợi tín hiệu định vị GPS... Vui lòng ra nơi thoáng hoặc bấm "Thử lại".',
        );
      } else if (state.isLoading) {
        state = state.copyWith(isLoading: false, errorMessage: null);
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
    final distToBoundary =
        GeoUtils.distanceToCampusBoundary(latLng, nearestCampus);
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
      isGpsServiceDisabled: false,
      isPermissionDeniedForever: false,
      isSimulatedByAdmin: false,
      errorMessage: null,
    );
  }

  /// Bắt buộc làm mới vị trí GPS ngay lập tức (khi người dùng bấm nút Định vị hoặc Thử lại)
  Future<void> refreshLocation() async {
    _isPaused = false;
    state = state.copyWith(
      isSimulatedByAdmin: false,
      isLoading: true,
      errorMessage: null,
    );
    await _startOrJoinInit(forceRestart: true);
  }

  /// Kích hoạt trực tiếp từ thao tác chạm (User Gesture) của người dùng.
  /// Trên Web (Safari iOS & Chrome Android), việc gọi từ nút bấm là bắt buộc
  /// để trình duyệt không chặn pop-up xin quyền vị trí native.
  Future<bool> requestPermissionAndStart() async {
    _isPaused = false;
    state = state.copyWith(
      isSimulatedByAdmin: false,
      isLoading: true,
      errorMessage: null,
    );
    await _startOrJoinInit(
      forceRestart: true,
      openSettingsIfBlocked: true,
    );
    return state.hasRealGpsFix;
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

  /// Tạm dừng stream GPS để tiết kiệm pin khi rời màn hình bản đồ
  void pauseLocation() {
    if (_isPaused) return;
    _isPaused = true;
    _initGeneration++;
    _cancelPositionStream();
    debugPrint('[LocationNotifier] GPS stream paused to conserve battery.');
  }

  /// Tiếp tục cập nhật vị trí khi quay lại màn hình bản đồ
  void resumeLocation() {
    final wasPaused = _isPaused;
    _isPaused = false;
    if (wasPaused || _positionSubscription == null) {
      debugPrint('[LocationNotifier] GPS stream resumed.');
      _startOrJoinInit();
    }
  }

  @override
  void dispose() {
    _initGeneration++;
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
