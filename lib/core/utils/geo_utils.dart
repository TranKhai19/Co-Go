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

  /// Find the nearest DTU campus to the given coordinates
  static DtuCampus getNearestCampus(LatLng location) {
    DtuCampus nearest = AppConfig.campuses.first;
    double minDistance = double.infinity;

    for (final campus in AppConfig.campuses) {
      final d = distanceMeters(location, campus.center);
      if (d < minDistance) {
        minDistance = d;
        nearest = campus;
      }
    }
    return nearest;
  }

  /// Distance in meters to the nearest DTU campus center
  static double distanceToNearestCampus(LatLng location) {
    double minDistance = double.infinity;
    for (final campus in AppConfig.campuses) {
      final d = distanceMeters(location, campus.center);
      if (d < minDistance) {
        minDistance = d;
      }
    }
    return minDistance;
  }

  /// Check if the given location is inside ANY DTU campus (using respective allowed radius)
  static bool isWithinDTUCampus(LatLng location) {
    for (final campus in AppConfig.campuses) {
      if (distanceMeters(location, campus.center) <= campus.radiusMeters) {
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
    if (meters < 10) {
      return '${meters.toStringAsFixed(1)} m';
    } else if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    }
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }
}
