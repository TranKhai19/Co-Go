import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';

class BoundarySaveResult {
  final bool isSuccess;
  final bool isSavedLocally;
  final bool isSavedToCloud;
  final String? errorMessage;

  const BoundarySaveResult({
    required this.isSuccess,
    required this.isSavedLocally,
    required this.isSavedToCloud,
    this.errorMessage,
  });
}

class CampusBoundaryRepository {
  static const String _storageKey = 'co_go_campus_boundaries_cache';

  static final CampusBoundaryRepository _instance = CampusBoundaryRepository._internal();
  factory CampusBoundaryRepository() => _instance;

  /// Map of campusId -> List<LatLng> polygon points
  final Map<String, List<LatLng>> _boundaryPolygons = {};
  bool _isCacheLoaded = false;

  CampusBoundaryRepository._internal() {
    _initDefaults();
    _loadFromCache();
  }

  void _initDefaults() {
    _boundaryPolygons['quang_trung'] = List<LatLng>.from(AppConfig.campusQuangTrungPolygon);
    _boundaryPolygons['120_hoang_minh_thao'] = List<LatLng>.from(AppConfig.campusHoangMinhThaoPolygon);
  }

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_storageKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        decoded.forEach((key, val) {
          if (val is List) {
            final List<LatLng> pts = [];
            for (final p in val) {
              if (p is List && p.length >= 2) {
                final lat = (p[0] as num).toDouble();
                final lng = (p[1] as num).toDouble();
                pts.add(LatLng(lat, lng));
              }
            }
            if (pts.length >= 3) {
              _boundaryPolygons[key] = pts;
              _syncToAppConfig(key, pts);
            }
          }
        });
        _isCacheLoaded = true;
        debugPrint('[CampusBoundaryRepository] Loaded boundaries from local cache successfully.');
      }
    } catch (e) {
      debugPrint('[CampusBoundaryRepository] Error loading local boundary cache: $e');
    }
  }

  Future<void> _saveToCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<String, List<List<double>>> dataToEncode = {};
      _boundaryPolygons.forEach((k, v) {
        dataToEncode[k] = v.map((p) => [p.latitude, p.longitude]).toList();
      });
      await prefs.setString(_storageKey, jsonEncode(dataToEncode));
    } catch (e) {
      debugPrint('[CampusBoundaryRepository] Error saving boundary cache: $e');
    }
  }

  List<LatLng> getPolygon(String campusId) {
    return _boundaryPolygons[campusId] ?? (campusId == 'quang_trung'
        ? AppConfig.campusQuangTrungPolygon
        : AppConfig.campusHoangMinhThaoPolygon);
  }

  /// Tải ranh giới từ Supabase table `campus_boundaries` và đồng bộ cache
  Future<Map<String, List<LatLng>>> fetchBoundaries() async {
    if (!_isCacheLoaded) {
      await _loadFromCache();
    }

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
        await _saveToCache();
      } catch (e) {
        debugPrint('[CampusBoundaryRepository] Supabase fetch boundaries error: $e');
      }
    }
    return Map.unmodifiable(_boundaryPolygons);
  }

  /// Cập nhật ranh giới từ realtime broadcast
  void updateFromRemote(String campusId, List<LatLng> points) {
    if (points.length < 3) return;
    _boundaryPolygons[campusId] = List<LatLng>.from(points);
    _syncToAppConfig(campusId, points);
    _saveToCache();
  }

  /// Lưu ranh giới đa giác do Admin vẽ lên Supabase và cache cục bộ
  Future<BoundarySaveResult> saveBoundary(String campusId, List<LatLng> newPolygon) async {
    if (newPolygon.length < 3) {
      return const BoundarySaveResult(
        isSuccess: false,
        isSavedLocally: false,
        isSavedToCloud: false,
        errorMessage: 'Đa giác phải có ít nhất 3 đỉnh!',
      );
    }

    // 1. Lưu ngay vào RAM & AppConfig & Local Cache để không bao giờ bị mất khi reload
    _boundaryPolygons[campusId] = List<LatLng>.from(newPolygon);
    _syncToAppConfig(campusId, newPolygon);
    await _saveToCache();

    bool savedToCloud = false;
    String? cloudError;

    // 2. Lưu lên Supabase
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final jsonPolygon = newPolygon.map((p) => [p.latitude, p.longitude]).toList();
        final nowIso = DateTime.now().toIso8601String();

        // Thử UPDATE trước (vì id '120_hoang_minh_thao' và 'quang_trung' thường đã có sẵn)
        final updateRes = await client.from('campus_boundaries').update({
          'polygon': jsonPolygon,
          'updated_at': nowIso,
        }).eq('id', campusId).select('id');

        if ((updateRes as List).isNotEmpty) {
          savedToCloud = true;
          debugPrint('[CampusBoundaryRepository] Successfully updated $campusId in Supabase.');
        } else {
          // Nếu chưa có row thì UPSERT với đầy đủ các trường bắt buộc
          final campus = AppConfig.campuses.firstWhere(
            (c) => c.id == campusId,
            orElse: () => AppConfig.campuses.first,
          );

          await client.from('campus_boundaries').upsert({
            'id': campusId,
            'name': campus.name,
            'short_name': campus.shortName,
            'address': campus.address,
            'center_lat': campus.center.latitude,
            'center_lng': campus.center.longitude,
            'polygon': jsonPolygon,
            'updated_at': nowIso,
          });
          savedToCloud = true;
          debugPrint('[CampusBoundaryRepository] Successfully upserted $campusId to Supabase.');
        }
      } catch (e) {
        cloudError = e.toString();
        debugPrint('[CampusBoundaryRepository] Error saving boundary to Supabase: $e');
      }
    }

    return BoundarySaveResult(
      isSuccess: true, // Vì đã lưu cache thành công
      isSavedLocally: true,
      isSavedToCloud: savedToCloud,
      errorMessage: cloudError,
    );
  }

  /// Khôi phục ranh giới mặc định
  Future<BoundarySaveResult> resetToDefault(String campusId) async {
    final defaults = campusId == 'quang_trung'
        ? AppConfig.campusQuangTrungPolygon
        : AppConfig.campusHoangMinhThaoPolygon;
    return saveBoundary(campusId, defaults);
  }

  void _syncToAppConfig(String campusId, List<LatLng> points) {
    AppConfig.updateCampusPolygon(campusId, points);
  }
}
