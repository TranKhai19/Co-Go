import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';

class CampusBoundaryRepository {
  /// Map of campusId -> List<LatLng> polygon points
  final Map<String, List<LatLng>> _boundaryPolygons = {};

  CampusBoundaryRepository() {
    _initDefaults();
  }

  void _initDefaults() {
    _boundaryPolygons['quang_trung'] = List<LatLng>.from(AppConfig.campusQuangTrungPolygon);
    _boundaryPolygons['120_hoang_minh_thao'] = List<LatLng>.from(AppConfig.campusHoangMinhThaoPolygon);
  }

  List<LatLng> getPolygon(String campusId) {
    return _boundaryPolygons[campusId] ?? (campusId == 'quang_trung'
        ? AppConfig.campusQuangTrungPolygon
        : AppConfig.campusHoangMinhThaoPolygon);
  }

  /// Tải ranh giới từ Supabase table `campus_boundaries`
  Future<Map<String, List<LatLng>>> fetchBoundaries() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final response = await client.from('campus_boundaries').select();
        for (final row in (response as List)) {
          final id = row['id'] as String?;
          final rawPoly = row['polygon'];
          if (id != null && rawPoly is List) {
            final List<LatLng> points = [];
            for (final p in rawPoly) {
              if (p is List && p.length >= 2) {
                final lat = (p[0] as num).toDouble();
                final lng = (p[1] as num).toDouble();
                points.add(LatLng(lat, lng));
              }
            }
            if (points.length >= 3) {
              _boundaryPolygons[id] = points;
              _syncToAppConfig(id, points);
            }
          }
        }
      } catch (e) {
        debugPrint('[CampusBoundaryRepository] Supabase fetch boundaries error: $e');
      }
    }
    return Map.unmodifiable(_boundaryPolygons);
  }

  /// Lưu ranh giới đa giác do Admin vẽ lên Supabase
  Future<bool> saveBoundary(String campusId, List<LatLng> newPolygon) async {
    if (newPolygon.length < 3) return false;

    _boundaryPolygons[campusId] = List<LatLng>.from(newPolygon);
    _syncToAppConfig(campusId, newPolygon);

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final jsonPolygon = newPolygon.map((p) => [p.latitude, p.longitude]).toList();
        await client.from('campus_boundaries').upsert({
          'id': campusId,
          'polygon': jsonPolygon,
          'updated_at': DateTime.now().toIso8601String(),
        });
        debugPrint('[CampusBoundaryRepository] Successfully saved $campusId boundary with ${newPolygon.length} vertices.');
        return true;
      } catch (e) {
        debugPrint('[CampusBoundaryRepository] Error saving boundary to Supabase: $e');
      }
    }
    return true;
  }

  /// Khôi phục ranh giới mặc định
  Future<bool> resetToDefault(String campusId) async {
    final defaults = campusId == 'quang_trung'
        ? AppConfig.campusQuangTrungPolygon
        : AppConfig.campusHoangMinhThaoPolygon;
    return saveBoundary(campusId, defaults);
  }

  void _syncToAppConfig(String campusId, List<LatLng> points) {
    AppConfig.updateCampusPolygon(campusId, points);
  }
}
