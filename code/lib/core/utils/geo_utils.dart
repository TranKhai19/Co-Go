import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';

class GeoUtils {
  /// Calculate distance in meters between two coordinates using the Haversine formula
  static double distanceMeters(LatLng from, LatLng to) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = _degreesToRadians(to.latitude - from.latitude);
    final double dLng = _degreesToRadians(to.longitude - from.longitude);

    final double lat1 = _degreesToRadians(from.latitude);
    final double lat2 = _degreesToRadians(to.latitude);

    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.sin(dLng / 2) * math.sin(dLng / 2) * math.cos(lat1) * math.cos(lat2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusMeters * c;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * (math.pi / 180.0);
  }

  static double _radiansToDegrees(double radians) {
    return radians * (180.0 / math.pi);
  }

  /// Tính góc phương vị (Azimuth / Bearing) từ điểm A đến điểm B theo độ (0° - 360°)
  /// 0°: Bắc, 90°: Đông, 180°: Nam, 270°: Tây
  static double calculateBearing(LatLng from, LatLng to) {
    final lat1 = _degreesToRadians(from.latitude);
    final lat2 = _degreesToRadians(to.latitude);
    final dLng = _degreesToRadians(to.longitude - from.longitude);

    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);

    final initialBearing = math.atan2(y, x);
    final bearingDegrees = (_radiansToDegrees(initialBearing) + 360.0) % 360.0;
    return bearingDegrees;
  }

  /// Tên hướng địa lý theo tiếng Việt (Bắc, Đông Bắc, Đông, Đông Nam, Nam, Tây Nam, Tây, Tây Bắc)
  static String getCardinalDirection(double bearing) {
    final normalized = (bearing % 360.0 + 360.0) % 360.0;
    if (normalized >= 337.5 || normalized < 22.5) {
      return 'Bắc';
    } else if (normalized >= 22.5 && normalized < 67.5) {
      return 'Đông Bắc';
    } else if (normalized >= 67.5 && normalized < 112.5) {
      return 'Đông';
    } else if (normalized >= 112.5 && normalized < 157.5) {
      return 'Đông Nam';
    } else if (normalized >= 157.5 && normalized < 202.5) {
      return 'Nam';
    } else if (normalized >= 202.5 && normalized < 247.5) {
      return 'Tây Nam';
    } else if (normalized >= 247.5 && normalized < 292.5) {
      return 'Tây';
    } else {
      return 'Tây Bắc';
    }
  }

  /// Ký hiệu hướng viết tắt (B, ĐB, Đ, ĐN, N, TN, T, TB)
  static String getShortCardinalDirection(double bearing) {
    final normalized = (bearing % 360.0 + 360.0) % 360.0;
    if (normalized >= 337.5 || normalized < 22.5) return 'B';
    if (normalized >= 22.5 && normalized < 67.5) return 'ĐB';
    if (normalized >= 67.5 && normalized < 112.5) return 'Đ';
    if (normalized >= 112.5 && normalized < 157.5) return 'ĐN';
    if (normalized >= 157.5 && normalized < 202.5) return 'N';
    if (normalized >= 202.5 && normalized < 247.5) return 'TN';
    if (normalized >= 247.5 && normalized < 292.5) return 'T';
    return 'TB';
  }

  /// Mũi tên chỉ hướng tương ứng với góc phương vị
  static String getDirectionArrow(double bearing) {
    final normalized = (bearing % 360.0 + 360.0) % 360.0;
    if (normalized >= 337.5 || normalized < 22.5) return '↑';
    if (normalized >= 22.5 && normalized < 67.5) return '↗';
    if (normalized >= 67.5 && normalized < 112.5) return '→';
    if (normalized >= 112.5 && normalized < 157.5) return '↘';
    if (normalized >= 157.5 && normalized < 202.5) return '↓';
    if (normalized >= 202.5 && normalized < 247.5) return '↙';
    if (normalized >= 247.5 && normalized < 292.5) return '←';
    return '↖';
  }

  /// Thuật toán Ray-Casting xác định điểm có nằm hoàn toàn bên trong đa giác hay không
  static bool isPointInPolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;

    bool inside = false;
    final n = polygon.length;
    double p1Lat = polygon[0].latitude;
    double p1Lng = polygon[0].longitude;

    for (int i = 0; i <= n; i++) {
      final p2 = polygon[i % n];
      final p2Lat = p2.latitude;
      final p2Lng = p2.longitude;

      if (point.longitude > math.min(p1Lng, p2Lng)) {
        if (point.longitude <= math.max(p1Lng, p2Lng)) {
          if (point.latitude <= math.max(p1Lat, p2Lat)) {
            if (p1Lng != p2Lng) {
              final xinters = (point.longitude - p1Lng) *
                      (p2Lat - p1Lat) /
                      (p2Lng - p1Lng) +
                  p1Lat;
              if (p1Lat == p2Lat || point.latitude <= xinters) {
                inside = !inside;
              }
            }
          }
        }
      }
      p1Lat = p2Lat;
      p1Lng = p2Lng;
    }

    return inside;
  }

  /// Khoảng cách từ một điểm đến một đoạn thẳng (tính bằng mét)
  static double distancePointToSegment(LatLng point, LatLng segStart, LatLng segEnd) {
    const double latPerMeter = 111139.0;
    const double lngPerMeter = 106834.0; // Tại vĩ độ 16 độ Bắc (Đà Nẵng)

    final px = point.latitude * latPerMeter;
    final py = point.longitude * lngPerMeter;
    final x1 = segStart.latitude * latPerMeter;
    final y1 = segStart.longitude * lngPerMeter;
    final x2 = segEnd.latitude * latPerMeter;
    final y2 = segEnd.longitude * lngPerMeter;

    final dx = x2 - x1;
    final dy = y2 - y1;
    final segLenSq = dx * dx + dy * dy;

    if (segLenSq == 0) {
      final ddx = px - x1;
      final ddy = py - y1;
      return math.sqrt(ddx * ddx + ddy * ddy);
    }

    final t = math.max(0.0, math.min(1.0, ((px - x1) * dx + (py - y1) * dy) / segLenSq));
    final projX = x1 + t * dx;
    final projY = y1 + t * dy;

    final ddx = px - projX;
    final ddy = py - projY;
    return math.sqrt(ddx * ddx + ddy * ddy);
  }

  /// Khoảng cách từ một điểm tới đường viền đa giác khuôn viên trường (mét)
  /// Nếu điểm nằm bên trong đa giác: trả về 0.0m
  /// Nếu điểm nằm bên ngoài đa giác: trả về khoảng cách ngắn nhất đến mép viền trường
  static double distanceToPolygonBoundary(LatLng point, List<LatLng> polygon) {
    if (polygon.isEmpty) return 0.0;
    if (isPointInPolygon(point, polygon)) return 0.0;

    double minDistance = double.infinity;
    final n = polygon.length;
    for (int i = 0; i < n; i++) {
      final segStart = polygon[i];
      final segEnd = polygon[(i + 1) % n];
      final d = distancePointToSegment(point, segStart, segEnd);
      if (d < minDistance) {
        minDistance = d;
      }
    }
    return minDistance;
  }

  /// Kiểm tra vị trí có thuộc một cơ sở DTU cụ thể không
  /// - Nếu cơ sở có polygon: điểm phải ở trong polygon HOẶC cách mép viền trường <= toleranceMeters (mặc định 5m).
  /// - Ra ngoài khuôn viên quá 5m sẽ bị chặn.
  static bool isWithinCampus(
    LatLng location,
    DtuCampus campus, {
    double toleranceMeters = AppConfig.maxOutOfCampusToleranceMeters,
  }) {
    if (campus.polygon.isNotEmpty) {
      if (isPointInPolygon(location, campus.polygon)) {
        return true;
      }
      return distanceToPolygonBoundary(location, campus.polygon) <= toleranceMeters;
    }
    return distanceMeters(location, campus.center) <= campus.radiusMeters;
  }

  /// Tính khoảng cách từ vị trí người chơi đến mép khuôn viên của một cơ sở
  static double distanceToCampusBoundary(LatLng location, DtuCampus campus) {
    if (campus.polygon.isNotEmpty) {
      return distanceToPolygonBoundary(location, campus.polygon);
    }
    final d = distanceMeters(location, campus.center);
    return math.max(0.0, d - campus.radiusMeters);
  }

  /// Find the nearest DTU campus to the given coordinates
  static DtuCampus getNearestCampus(LatLng location) {
    DtuCampus nearest = AppConfig.campuses.first;
    double minDistance = double.infinity;

    for (final campus in AppConfig.campuses) {
      final d = distanceToCampusBoundary(location, campus);
      if (d < minDistance) {
        minDistance = d;
        nearest = campus;
      }
    }
    return nearest;
  }

  /// Khoảng cách tới mép khuôn viên trường DTU gần nhất (0.0m nếu đang ở trong trường)
  static double distanceToNearestCampus(LatLng location) {
    double minDistance = double.infinity;
    for (final campus in AppConfig.campuses) {
      final d = distanceToCampusBoundary(location, campus);
      if (d < minDistance) {
        minDistance = d;
      }
    }
    return minDistance;
  }

  /// Kiểm tra tọa độ có nằm trong khuôn viên của bất kỳ cơ sở DTU nào không (dung sai tối đa 5m)
  static bool isWithinDTUCampus(
    LatLng location, {
    double toleranceMeters = AppConfig.maxOutOfCampusToleranceMeters,
  }) {
    for (final campus in AppConfig.campuses) {
      if (isWithinCampus(location, campus, toleranceMeters: toleranceMeters)) {
        return true;
      }
    }
    return false;
  }

  static bool isWithinAnyDTUCampus(LatLng location) => isWithinDTUCampus(location);

  /// Kiểm tra Cò có nằm trong bán kính xuất hiện 5m xung quanh người dùng hay không
  static bool isWithinVisibilityRange(LatLng userLocation, LatLng targetLocation) {
    return distanceMeters(userLocation, targetLocation) <=
        AppConfig.spawnVisibilityRadiusMeters;
  }

  /// Kiểm tra người dùng có đủ gần để bắt Cò hay không (trong bán kính 2.5m bù sai số GPS)
  static bool isWithinCatchRange(LatLng userLocation, LatLng targetLocation) {
    return distanceMeters(userLocation, targetLocation) <=
        AppConfig.maxCatchDistanceMeters;
  }

  /// Check if user is close enough to target Cò (trong bán kính bắt) - backward compatible
  static bool isWithinRadarRange(LatLng userLocation, LatLng targetLocation) {
    return isWithinCatchRange(userLocation, targetLocation);
  }

  /// Format distance into a human-friendly string (e.g., "0.8 m", "15 m", "1.2 km")
  static String formatDistance(double meters) {
    if (!meters.isFinite || meters.isNaN || meters < 0) {
      return '--';
    }
    if (meters < 10) {
      return '${meters.toStringAsFixed(1)} m';
    } else if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    }
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }
}
