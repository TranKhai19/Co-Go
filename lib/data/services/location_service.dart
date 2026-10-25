import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  // Tạo channel kết nối tới Android/iOS Native
  static const MethodChannel _antiCheatChannel =
      MethodChannel('com.cogo.anticheat/mock_location');
  /// 1. Xin quyền & Kiểm tra GPS thiết bị
  Future<bool> checkAndRequestPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Kiểm tra xem thiết bị có bật GPS không
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    // Kiểm tra trạng thái quyền truy cập GPS
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // Xin quyền nếu chưa có
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// Lấy tọa độ hiện tại (1 lần)
  Future<Position?> getCurrentLocation() async {
    final hasPermission = await checkAndRequestPermission();
    if (!hasPermission) return null;

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /// Đọc tọa độ thời gian thực (Stream - Cập nhật liên tục)
  Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // Cập nhật khi di chuyển từ 5m
      ),
    );
  }

  /// Kiểm tra cờ position.isMocked để phát hiện Fake GPS
  bool isMockLocation(Position position) {
    return position.isMocked;
  }
  /// Gọi Native Android check danh sách Package Fake GPS đã cài trên máy
  Future<bool> isFakeGpsInstalled() async {
    try {
      final bool isInstalled = await _antiCheatChannel.invokeMethod('checkFakeGpsApps');
      return isInstalled;
    } on PlatformException catch (_) {
      return false;
    }
  }
  /// Kiểm tra xem thiết bị Android có đang bật Developer Options không
  Future<bool> isDevModeEnabled() async {
    try {
      final bool isDevMode = await _antiCheatChannel.invokeMethod('isDeveloperOptionsEnabled');
      return isDevMode;
    } on PlatformException catch (_) {
      return false;
    }
  }
}