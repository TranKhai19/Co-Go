import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../../logic/providers/happy_hour_provider.dart';
import '../models/active_spawn.dart';
import '../models/co_type.dart';
import 'campus_boundary_repository.dart';

class SpawnFrequencyStats {
  final int total;
  final int commonCount;
  final int rareCount;
  final int bossCount;
  final int veryRareCount;

  const SpawnFrequencyStats({
    required this.total,
    required this.commonCount,
    required this.rareCount,
    required this.bossCount,
    required this.veryRareCount,
  });

  double get commonPercent => total > 0 ? (commonCount / total) * 100 : 0.0;
  double get rarePercent => total > 0 ? (rareCount / total) * 100 : 0.0;
  double get bossPercent => total > 0 ? (bossCount / total) * 100 : 0.0;
  double get veryRarePercent => total > 0 ? (veryRareCount / total) * 100 : 0.0;
}

class SpawnRepository {
  // In-memory cache of active spawns for instant map updates & offline demo
  List<ActiveSpawn> _localSpawns = [];
  int maxActiveSpawns = 200;

  SpawnRepository() {
    _localSpawns = _getSeedSpawns();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedLimit = prefs.getInt('co_go_max_active_spawns');
      if (cachedLimit != null && cachedLimit > 0) {
        maxActiveSpawns = cachedLimit;
      }
    } catch (_) {}

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client.from('game_settings').select().eq('key', 'max_active_spawns').maybeSingle();
        if (row != null && row['value'] != null) {
          final val = (row['value'] as num?)?.toInt() ?? int.tryParse(row['value'].toString());
          if (val != null && val > 0) {
            maxActiveSpawns = val.clamp(10, 800);
          }
        }
      } catch (_) {}
    }
  }

  /// Cập nhật giới hạn số lượng Cò xuất hiện tối đa (Admin, hỗ trợ mở rộng tới 800 con cho khuôn viên lớn)
  Future<void> setMaxSpawnsLimit(int limit) async {
    maxActiveSpawns = limit.clamp(10, 800);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('co_go_max_active_spawns', maxActiveSpawns);
    } catch (_) {}

    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('game_settings').upsert({
          'key': 'max_active_spawns',
          'value': maxActiveSpawns,
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (e) {
        debugPrint('[SpawnRepository] Error saving max_active_spawns: $e');
      }
    }
  }

  /// Xóa toàn bộ Cò trên bản đồ (Admin)
  Future<void> adminClearAllSpawns() async {
    _localSpawns = [];
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('active_spawns').update({'is_active': false}).eq('is_active', true);
      } catch (e) {
        debugPrint('[SpawnRepository] Clear spawns error: $e');
      }
    }
  }

  /// Tự động loại bỏ toàn bộ Cò đang hoạt động nằm ngoài ranh giới đa giác mới của cơ sở
  Future<int> pruneSpawnsOutsideBoundary(String campusId, List<LatLng> boundary) async {
    if (boundary.length < 3) return 0;

    final toRemove = <ActiveSpawn>[];
    for (final spawn in _localSpawns) {
      if (!spawn.isActive) continue;
      final loc = LatLng(spawn.lat, spawn.lng);
      final isQuangTrung = spawn.lat > 16.07;
      final matchesCampus = (campusId == 'quang_trung' && isQuangTrung) ||
          (campusId == '120_hoang_minh_thao' && !isQuangTrung);

      if (matchesCampus) {
        // Nếu nằm ngoài đa giác do admin vừa vẽ
        if (!GeoUtils.isPointInPolygon(loc, boundary)) {
          toRemove.add(spawn);
        }
      }
    }

    if (toRemove.isNotEmpty) {
      final idsToRemove = toRemove.map((s) => s.id).toSet();
      _localSpawns.removeWhere((s) => idsToRemove.contains(s.id));

      final client = SupabaseService.client;
      if (client != null) {
        try {
          final res = await client.from('v_active_spawns').select('id, lat, lng').eq('is_active', true);
          final supabaseIdsToDeactivate = <String>[];
          for (final row in (res as List)) {
            final lat = (row['lat'] as num).toDouble();
            final lng = (row['lng'] as num).toDouble();
            final isQuangTrung = lat > 16.07;
            final matches = (campusId == 'quang_trung' && isQuangTrung) ||
                (campusId == '120_hoang_minh_thao' && !isQuangTrung);
            if (matches && !GeoUtils.isPointInPolygon(LatLng(lat, lng), boundary)) {
              supabaseIdsToDeactivate.add(row['id'] as String);
            }
          }
          if (supabaseIdsToDeactivate.isNotEmpty) {
            await client
                .from('active_spawns')
                .update({'is_active': false})
                .inFilter('id', supabaseIdsToDeactivate);
            debugPrint('[SpawnRepository] Deactivated ${supabaseIdsToDeactivate.length} out-of-boundary spawns in Supabase.');
          }
        } catch (e) {
          debugPrint('[SpawnRepository] Error pruning Supabase spawns: $e');
        }
      }
      debugPrint('[SpawnRepository] Pruned ${toRemove.length} spawns outside boundary for $campusId');
    }
    return toRemove.length;
  }

  /// Tái tạo và rải Cò ngẫu nhiên NGHIÊM NGẶT BÊN TRONG ranh giới đa giác mới của Admin
  /// - [count]: Số lượng Cò cần sinh (do Admin tùy chỉnh)
  /// - [clearExisting]: Nếu true thì dọn Cò cũ của cơ sở trước khi sinh mới, nếu false thì sinh thêm vào
  Future<void> adminRespawnForCampus(String campusId, int count, {bool clearExisting = true}) async {
    // 1. Lấy ranh giới đa giác mới nhất từ CampusBoundaryRepository (do Admin vẽ hoặc mặc định)
    final boundaryRepo = CampusBoundaryRepository();
    final dynamicPolygon = boundaryRepo.getPolygon(campusId);

    final campus = AppConfig.campuses.firstWhere(
      (c) => c.id == campusId,
      orElse: () => AppConfig.campuses.first,
    );
    final polygon = (dynamicPolygon.length >= 3) ? dynamicPolygon : campus.polygon;
    final random = math.Random();

    // 2. Tìm chính xác bounding box của đa giác mới
    double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
    for (final pt in polygon) {
      if (pt.latitude < minLat) minLat = pt.latitude;
      if (pt.latitude > maxLat) maxLat = pt.latitude;
      if (pt.longitude < minLng) minLng = pt.longitude;
      if (pt.longitude > maxLng) maxLng = pt.longitude;
    }

    final List<ActiveSpawn> newSpawns = [];
    final client = SupabaseService.client;
    final prefix = campusId == 'quang_trung' ? 'adm-qt' : 'adm-hmt';
    final now = DateTime.now();
    final expire = now.add(const Duration(hours: 12));

    final coTypes = [
      CoType.allPokedex().firstWhere((c) => c.id == 'co_tan_sinh_vien'),
      CoType.allPokedex().firstWhere((c) => c.id == 'co_diem_danh_ho'),
      CoType.allPokedex().firstWhere((c) => c.id == 'co_chay_diem'),
      CoType.allPokedex().firstWhere((c) => c.id == 'co_thi_ho'),
    ];

    int attempts = 0;
    while (newSpawns.length < count && attempts < count * 50) {
      attempts++;
      final lat = minLat + random.nextDouble() * (maxLat - minLat);
      final lng = minLng + random.nextDouble() * (maxLng - minLng);
      final candidate = LatLng(lat, lng);

      // 3. THUẬT TOÁN RAY-CASTING KIỂM TRA CHẶT CHẼ TRONG ĐA GIÁC ĐÃ VẼ
      // Tuyệt đối không cho phép Cò lọt ra ngoài ranh giới
      if (GeoUtils.isPointInPolygon(candidate, polygon)) {
        final randTypeVal = random.nextDouble();
        final isHappyHour = HappyHourManager.isCurrentHappyHour;
        CoType type = coTypes[0]; // 50% Phổ thông
        if (randTypeVal > 0.95) {
          // Chỉ xuất hiện Cò Sử Thi (co_thi_ho) trong Giờ Vàng (12-13h & 16-17h hoặc Admin bật) - 5%
          type = isHappyHour ? coTypes[3] : coTypes[2];
        } else if (randTypeVal > 0.80) {
          type = coTypes[2]; // 15% Rất hiếm
        } else if (randTypeVal > 0.50) {
          type = coTypes[1]; // 30% Hiếm
        }

        final spawnId = '$prefix-${now.millisecondsSinceEpoch % 100000}-${newSpawns.length + 1}';
        final spawn = ActiveSpawn(
          id: spawnId,
          coTypeId: type.id,
          lat: lat,
          lng: lng,
          isActive: true,
          expiresAt: expire,
          coType: type,
        );
        newSpawns.add(spawn);
      }
    }

    if (clearExisting) {
      _localSpawns.removeWhere((s) => campusId == 'quang_trung' ? s.lat > 16.07 : s.lat < 16.07);

      if (client != null) {
        try {
          final res = await client.from('v_active_spawns').select('id, lat').eq('is_active', true);
          final toDeactivate = (res as List)
              .where((r) {
                final lat = (r['lat'] as num).toDouble();
                return campusId == 'quang_trung' ? lat > 16.07 : lat < 16.07;
              })
              .map((r) => r['id'] as String)
              .toList();
          if (toDeactivate.isNotEmpty) {
            await client.from('active_spawns').update({'is_active': false}).inFilter('id', toDeactivate);
            debugPrint('[SpawnRepository] Cleared ${toDeactivate.length} existing spawns in Supabase for $campusId');
          }
        } catch (e) {
          debugPrint('[SpawnRepository] Error clearing old campus spawns in Supabase: $e');
        }
      }
    }

    if (client != null && newSpawns.isNotEmpty) {
      try {
        final rows = newSpawns
            .map((s) => {
                  'co_type_id': s.coTypeId,
                  'geom': 'SRID=4326;POINT(${s.lng} ${s.lat})',
                  'is_active': true,
                  'expires_at': s.expiresAt.toIso8601String(),
                })
            .toList();
        await client.from('active_spawns').insert(rows);
      } catch (e) {
        debugPrint('[SpawnRepository] Error inserting new campus spawns in Supabase: $e');
      }
    }

    _localSpawns.addAll(newSpawns);
  }

  /// Quy định Giờ Vàng (Rush Hour / Happy Hour):
  /// Cò Sử Thi (co_thi_ho) CHỈ xuất hiện vào 12:00 - 13:00 và 16:00 - 17:00 (hoặc khi Admin bật)
  /// Trừ Cò Boss Sự Kiện (isEventBoss) do Admin chủ động thả
  List<ActiveSpawn> _applyHappyHourRule(List<ActiveSpawn> spawns) {
    if (HappyHourManager.isCurrentHappyHour) {
      return spawns;
    }
    final coTypes = CoType.allPokedex();
    final coChayDiem = coTypes.firstWhere((c) => c.id == 'co_chay_diem');

    return spawns.map((s) {
      if ((s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim') && !s.isEventBoss) {
        return s.copyWith(
          coTypeId: 'co_chay_diem',
          coType: coChayDiem,
        );
      }
      return s;
    }).toList();
  }

  /// Lọc nghiêm ngặt: Chỉ giữ lại Cò nằm 100% bên trong đa giác ranh giới của cơ sở
  List<ActiveSpawn> _filterOnlySpawnsInsideBoundary(List<ActiveSpawn> spawns) {
    final qtBoundary = CampusBoundaryRepository().getPolygon('quang_trung');
    final hmtBoundary = CampusBoundaryRepository().getPolygon('120_hoang_minh_thao');

    return spawns.where((spawn) {
      final loc = LatLng(spawn.lat, spawn.lng);
      final isQuangTrung = spawn.lat > 16.07;
      final boundary = isQuangTrung ? qtBoundary : hmtBoundary;
      return GeoUtils.isPointInPolygon(loc, boundary);
    }).toList();
  }

  /// Fetch active spawns from Supabase or fallback to seed data
  Future<List<ActiveSpawn>> fetchActiveSpawns() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        // Query active spawns view
        final response = await client
            .from('v_active_spawns')
            .select()
            .eq('is_active', true);

        final list = (response as List)
            .map((item) => ActiveSpawn.fromJson(item as Map<String, dynamic>))
            .toList();

        if (list.isNotEmpty) {
          final supabaseQt = list.where((s) => s.lat > 16.07).toList();
          final supabaseHmt = list.where((s) => s.lat < 16.07).toList();

          final seedSpawns = _getSeedSpawns();
          final seedQt = seedSpawns.where((s) => s.lat > 16.07).toList();
          final seedHmt = seedSpawns.where((s) => s.lat < 16.07).toList();

          final List<ActiveSpawn> merged = [];

          // 03 & K7/25 Quang Trung: Bảo toàn Cò Supabase và bổ sung đủ 100 Cò
          merged.addAll(supabaseQt);
          final neededQt = (100 - supabaseQt.length).clamp(0, 100);
          merged.addAll(seedQt.take(neededQt));

          // 120 Hoàng Minh Thảo: Bảo toàn Cò Supabase và bổ sung đủ 100 Cò
          merged.addAll(supabaseHmt);
          final neededHmt = (100 - supabaseHmt.length).clamp(0, 100);
          merged.addAll(seedHmt.take(neededHmt));

          // Preserve any inactive state marked locally
          final inactiveIds =
              _localSpawns.where((s) => !s.isActive).map((s) => s.id).toSet();
          final mapped = merged.map((s) {
            if (inactiveIds.contains(s.id)) {
              return s.copyWith(isActive: false);
            }
            return s;
          }).toList();

          // Lọc nghiêm ngặt: Chỉ giữ lại Cò nằm 100% trong ranh giới đa giác & tuân thủ Giờ Vàng
          _localSpawns = _applyHappyHourRule(_filterOnlySpawnsInsideBoundary(mapped));

          final active = _localSpawns.where((s) => s.isActive).toList();
          if (active.length > maxActiveSpawns) {
            return active.take(maxActiveSpawns).toList();
          }
          return active;
        }
      } catch (e) {
        debugPrint('[SpawnRepository] Supabase query failed: $e. Using local seed.');
      }
    }

    final inBoundary = _applyHappyHourRule(_filterOnlySpawnsInsideBoundary(_localSpawns));
    final fallback = inBoundary.where((s) => s.isActive).toList();
    if (fallback.length > maxActiveSpawns) {
      return fallback.take(maxActiveSpawns).toList();
    }
    return fallback;
  }

  /// Filter spawns for a specific campus by ID ('quang_trung' or '120_hoang_minh_thao')
  List<ActiveSpawn> getSpawnsForCampus(String campusId, {bool activeOnly = true}) {
    final spawns = activeOnly ? _localSpawns.where((s) => s.isActive) : _localSpawns;
    if (campusId == 'quang_trung' || campusId == '03_quang_trung' || campusId == 'k7_25_quang_trung') {
      return spawns.where((s) => s.id.startsWith('sp-qt-') || s.lat > 16.07).toList();
    } else {
      return spawns.where((s) => s.id.startsWith('sp-hmt-') || s.id.startsWith('sp-0') || s.lat < 16.07).toList();
    }
  }

  /// Calculate spawn frequency and rarity distribution statistics for a campus
  SpawnFrequencyStats getSpawnFrequencyStats([String? campusId]) {
    final pool = campusId != null
        ? getSpawnsForCampus(campusId, activeOnly: false)
        : _localSpawns;

    final total = pool.length;
    final common = pool.where((s) => s.coTypeId == 'co_tan_sinh_vien' || s.coTypeId == 'co_trang').length;
    final rare = pool.where((s) => s.coTypeId == 'co_diem_danh_ho' || s.coTypeId == 'co_xam').length;
    final boss = pool.where((s) => s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim').length;
    final veryRare = pool.where((s) => s.coTypeId == 'co_chay_diem' || s.coTypeId == 'co_hong').length;

    return SpawnFrequencyStats(
      total: total,
      commonCount: common,
      rareCount: rare,
      bossCount: boss,
      veryRareCount: veryRare,
    );
  }

  /// Mark spawn as caught/inactive locally và tự động kích hoạt hồi sinh Cò mới (Dynamic Auto-Respawn)
  void markSpawnInactive(String spawnId, {bool enableAutoRespawn = true}) {
    ActiveSpawn? caughtSpawn;
    _localSpawns = _localSpawns.map((s) {
      if (s.id == spawnId) {
        caughtSpawn = s;
        return s.copyWith(isActive: false);
      }
      return s;
    }).toList();

    // Tự động hồi sinh bù lại 1 Cò mới sau 20-30 giây trong khuôn viên
    if (enableAutoRespawn && caughtSpawn != null) {
      final campusId = caughtSpawn!.lat > 16.07 ? 'quang_trung' : '120_hoang_minh_thao';
      _scheduleAutoRespawn(campusId);
    }
  }

  void _scheduleAutoRespawn(String campusId) {
    Future.delayed(const Duration(seconds: 25), () {
      final isQt = campusId == 'quang_trung';
      final activeInCampus = _localSpawns
          .where((s) => s.isActive && (isQt ? s.lat > 16.07 : s.lat < 16.07))
          .length;

      // Nếu số Cò còn lại đang thấp hơn giới hạn phân bổ, tự động bù thêm 1 Cò ngẫu nhiên trong biên
      if (activeInCampus < maxActiveSpawns) {
        adminRespawnForCampus(campusId, 1, clearExisting: false);
        debugPrint('[SpawnRepository] Auto-respawn 1 Cò mới cho cơ sở $campusId để duy trì nguồn Cò liên tục!');
      }
    });
  }

  /// Reset all spawns to active (both local seed & Supabase if connected)
  Future<void> resetSpawns() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('active_spawns').update({
          'is_active': true,
          'expires_at': DateTime.now().add(const Duration(hours: 12)).toIso8601String(),
        }).neq('id', '00000000-0000-0000-0000-000000000000');
      } catch (e) {
        debugPrint('[SpawnRepository] Supabase spawns reset error: $e');
      }
    }
    _localSpawns = _getSeedSpawns();
  }

  /// Reset spawns specifically for a given campus
  void resetSpawnsForCampus(String campusId) {
    final isQt = campusId == '03_quang_trung' || campusId == 'quang_trung';
    final freshSeed = _getSeedSpawns();
    final freshCampusSpawns = isQt
        ? freshSeed.where((s) => s.id.startsWith('sp-qt-'))
        : freshSeed.where((s) => s.id.startsWith('sp-hmt-'));

    _localSpawns = _localSpawns.map((existing) {
      final match = freshCampusSpawns.where((f) => f.id == existing.id);
      if (match.isNotEmpty) {
        return match.first;
      }
      return existing;
    }).toList();
  }

  /// Seed Spawns with exact Balancing Sheet distribution:
  /// 50% Phổ thông (Trắng), 30% Hiếm (Xám), 15% Rất hiếm (Hồng), 5% Sử thi / Boss (Vàng Kim)
  static List<ActiveSpawn> _getSeedSpawns() {
    final now = DateTime.now();
    final expireTime = now.add(const Duration(hours: 12));

    // 4 loài Cò chuẩn theo Bảng Cân Bằng Thông Số (Balancing Sheet)
    const coTanSinhVien = CoType(
      id: 'co_tan_sinh_vien',
      name: 'Cò Tân Sinh Viên',
      titleVi: 'Cò Trắng - Sứ giả phổ thông',
      description: 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn". Dễ tiếp cận và bắt trong cự ly 1m.',
      rarity: 'common',
      baseCatchRate: 0.70, // P_base = 0.70
      moveSpeed: 2.0,      // v = 2.0
      fleeRate: 0.10,      // P_flee = 0.10
      exp: 10,             // EXP = 10
    );

    const coDiemDanhHo = CoType(
      id: 'co_diem_danh_ho',
      name: 'Cò Điểm Danh Hộ',
      titleVi: 'Cò Xám - Sát thủ quẹt thẻ',
      description: 'Trùm hoodie, khẩu trang, cả chùm thẻ sinh viên. Nhanh nhẹn hơn, lén lút men theo mép giảng đường.',
      rarity: 'rare',
      baseCatchRate: 0.55, // P_base = 0.55
      moveSpeed: 3.0,      // v = 3.0
      fleeRate: 0.20,      // P_flee = 0.20
      exp: 25,             // EXP = 25
    );

    const coChayDiem = CoType(
      id: 'co_chay_diem',
      name: 'Cò Chạy Điểm',
      titleVi: 'Cò Hồng - Thánh nâng điểm',
      description: 'Vest xám, cặp hồ sơ, dép tổ ong. Lướt giật cục, đổi hướng liên tục, khó tiếp cận hơn.',
      rarity: 'very_rare',
      baseCatchRate: 0.38, // P_base = 0.38
      moveSpeed: 4.2,      // v = 4.2
      fleeRate: 0.30,      // P_flee = 0.30
      exp: 60,             // EXP = 60
    );

    const coThiHo = CoType(
      id: 'co_thi_ho',
      name: 'Cò Thi Hộ',
      titleVi: 'Cò Vàng Kim - Trùm Sử Thi "Quyết Thi"',
      description: 'Áo cử nhân, Casio 580, bút chì khổng lồ. Cực kỳ hiếm (3%), chỉ xuất hiện tại các điểm thi quan trọng.',
      rarity: 'boss',
      baseCatchRate: 0.20, // P_base = 0.20
      moveSpeed: 6.0,      // v = 6.0
      fleeRate: 0.45,      // P_flee = 0.45
      exp: 200,            // EXP = 200
    );

    // =========================================================================
    // =========================================================================
    // CƠ SỞ 03 & K7/25 QUANG TRUNG (Hải Châu, Đà Nẵng - Cùng 1 khuôn viên)
    // =========================================================================
    final quangTrungLandmarks = [
      AppConfig.campus03QuangTrung, // Tòa nhà 03 Quang Trung (16.07478, 108.22285)
      AppConfig.campusK725QuangTrung, // Khối nhà K7/25 Quang Trung (16.07452, 108.22295)
      const LatLng(16.074700, 108.222800), // Sảnh chính 03 Quang Trung
      const LatLng(16.074600, 108.223000), // Cổng vào Kiệt 7 Quang Trung
      const LatLng(16.074450, 108.222850), // Ban Đào tạo & Khối phòng học K7/25
      const LatLng(16.074720, 108.222680), // Thư viện số DTU Quang Trung
      const LatLng(16.074550, 108.222650), // Căn-tin sinh viên Quang Trung
      const LatLng(16.074620, 108.222720), // Sân trường & Khu tự học
    ];

    final qtPolygon = CampusBoundaryRepository().getPolygon('quang_trung');
    final quangTrungSpawns = _buildCampusSpawns(
      prefix: 'sp-qt',
      center: AppConfig.campusQuangTrung,
      maxRadiusMeters: 55.0,
      polygon: qtPolygon,
      expireTime: expireTime,
      coCommon: coTanSinhVien,
      coRare: coDiemDanhHo,
      coVeryRare: coChayDiem,
      coBoss: coThiHo,
      landmarks: quangTrungLandmarks,
    );

    // =========================================================================
    // CƠ SỞ 120 HOÀNG MINH THẢO (Hòa Khánh Nam, Liên Chiểu, Đà Nẵng)
    // Bao quát toàn bộ các khối nhà: Tòa C, Tòa D, Tòa G, Tòa F, TT Điện Điện Tử
    // =========================================================================
    final hoangMinhThaoLandmarks = [
      AppConfig.campusHoangMinhThao, // Sân trung tâm trường (16.04929, 108.16010)
      const LatLng(16.04880, 108.15960), // Tòa nhà D
      const LatLng(16.04980, 108.16040), // Tòa nhà G
      const LatLng(16.05040, 108.15960), // Tòa nhà F
      const LatLng(16.04850, 108.15760), // Tòa nhà C
      const LatLng(16.05010, 108.16020), // TT Điện Điện Tử
      const LatLng(16.04960, 108.15840), // Khu Duy Tân HKN (Hành chính)
      const LatLng(16.04930, 108.16065), // Cổng chính đường Hoàng Minh Thảo
    ];

    final hmtPolygon = CampusBoundaryRepository().getPolygon('120_hoang_minh_thao');
    final hoangMinhThaoSpawns = _buildCampusSpawns(
      prefix: 'sp-hmt',
      center: AppConfig.campusHoangMinhThao,
      maxRadiusMeters: 140.0,
      polygon: hmtPolygon,
      expireTime: expireTime,
      coCommon: coTanSinhVien,
      coRare: coDiemDanhHo,
      coVeryRare: coChayDiem,
      coBoss: coThiHo,
      landmarks: hoangMinhThaoLandmarks,
    );

    return [...quangTrungSpawns, ...hoangMinhThaoSpawns];
  }

  /// Helper to build exactly 100 spawns per campus satisfying the Balancing Sheet:
  /// - 50 Common (50%)
  /// - 30 Rare (30%)
  /// - 15 Very Rare (15%)
  /// - 5 Boss / Sử thi (5%)
  static List<ActiveSpawn> _buildCampusSpawns({
    required String prefix,
    required LatLng center,
    required double maxRadiusMeters,
    required DateTime expireTime,
    required CoType coCommon,
    required CoType coRare,
    required CoType coVeryRare,
    required CoType coBoss,
    required List<LatLng> landmarks,
    List<LatLng>? polygon,
  }) {
    final spawns = <ActiveSpawn>[];
    const latPerMeter = 0.00000898;
    const lngPerMeter = 0.00000936;

    final points = <LatLng>[];

    // 1. Điểm xuất hiện gần tâm trường (phải nằm trong đa giác ranh giới)
    final p1 = LatLng(center.latitude + 0.9 * latPerMeter, center.longitude + 0.8 * lngPerMeter);
    final p2 = LatLng(center.latitude - 2.5 * latPerMeter, center.longitude + 2.8 * lngPerMeter);
    if (polygon == null || GeoUtils.isPointInPolygon(p1, polygon)) points.add(p1);
    if (polygon == null || GeoUtils.isPointInPolygon(p2, polygon)) points.add(p2);

    // 2. Điểm xuất hiện tại các tòa nhà & địa danh chính của trường (phải nằm trong đa giác ranh giới)
    for (int i = 0; i < landmarks.length; i++) {
      final lm = landmarks[i];
      final offsetAngle = (i * 45.0) * (math.pi / 180.0);
      final dLat = 1.5 * math.cos(offsetAngle) * latPerMeter;
      final dLng = 1.5 * math.sin(offsetAngle) * lngPerMeter;
      final pt = LatLng(lm.latitude + dLat, lm.longitude + dLng);
      if (polygon == null || GeoUtils.isPointInPolygon(pt, polygon)) {
        points.add(pt);
      }
    }

    // 3. Phân bổ các điểm Cò còn lại phủ đều bên trong đường viền khuôn viên trường
    int step = 0;
    int safetyLoops = 0;
    while (points.length < 100 && safetyLoops < 800) {
      safetyLoops++;
      step++;

      LatLng candidate;
      if (polygon != null && polygon.isNotEmpty && landmarks.length >= 2) {
        // Tạo điểm ngẫu nhiên giữa các khối tòa nhà bên trong khuôn viên
        final lm1 = landmarks[step % landmarks.length];
        final lm2 = landmarks[(step + 3) % landmarks.length];
        final factor = ((step * 7) % 100) / 100.0;
        final jitterAngle = (step * 137.5) * (math.pi / 180.0);
        final jitterDist = ((step * 3) % 18) - 9.0;

        final midLat = lm1.latitude + (lm2.latitude - lm1.latitude) * factor;
        final midLng = lm1.longitude + (lm2.longitude - lm1.longitude) * factor;
        candidate = LatLng(
          midLat + jitterDist * math.cos(jitterAngle) * latPerMeter,
          midLng + jitterDist * math.sin(jitterAngle) * lngPerMeter,
        );

        if (!GeoUtils.isPointInPolygon(candidate, polygon)) {
          continue; // Chỉ chấp nhận tọa độ nằm hoàn toàn bên trong ranh giới trường
        }
      } else {
        final angle = (step * 137.5077) * (math.pi / 180.0);
        final bandIndex = step % 8;
        final baseRadius = 6.0 + (bandIndex * ((maxRadiusMeters - 8.0) / 7.0));
        final jitter = ((step * 5) % 7) - 3.0;
        final radiusMeters = math.min(maxRadiusMeters, math.max(5.0, baseRadius + jitter));

        final dLat = radiusMeters * math.cos(angle) * latPerMeter;
        final dLng = radiusMeters * math.sin(angle) * lngPerMeter;
        candidate = LatLng(center.latitude + dLat, center.longitude + dLng);
      }

      points.add(candidate);
    }

    // Assign types strictly following the Balancing Sheet:
    // - 50 Common (index 0..49)   -> 50%
    // - 30 Rare (index 50..79)     -> 30%
    // - 15 Very Rare (index 80..94)-> 15%
    // - 5 Boss / Sử thi (index 95..99) -> 5%
    // Total = 100 spawns
    final totalCount = points.length;
    for (int i = 0; i < totalCount; i++) {
      final idNum = (i + 1).toString().padLeft(3, '0');
      final id = '$prefix-$idNum';
      final pt = points[i];

      final ratio = totalCount > 0 ? i / totalCount : 0.0;
      CoType type;
      if (ratio < 0.50) {
        type = coCommon;
      } else if (ratio < 0.80) {
        type = coRare;
      } else if (ratio < 0.95) {
        type = coVeryRare;
      } else {
        type = coBoss;
      }

      spawns.add(ActiveSpawn(
        id: id,
        coTypeId: type.id,
        lat: pt.latitude,
        lng: pt.longitude,
        isActive: true,
        expiresAt: expireTime,
        coType: type,
      ));
    }

    return spawns;
  }

  /// Kích hoạt Cò Boss Đặc Biệt (Drop Event Spawn) vào buổi tối hoặc sự kiện do Admin điều khiển
  Future<List<ActiveSpawn>> dropEventBoss({
    required String campusId,
    LatLng? targetLocation,
    int count = 1,
    String? customTitle,
  }) async {
    final boundaryRepo = CampusBoundaryRepository();
    final dynamicPolygon = boundaryRepo.getPolygon(campusId);
    final campus = AppConfig.campuses.firstWhere(
      (c) => c.id == campusId,
      orElse: () => AppConfig.campuses.first,
    );
    final polygon = (dynamicPolygon.length >= 3) ? dynamicPolygon : campus.polygon;
    final random = math.Random();
    final client = SupabaseService.client;
    final now = DateTime.now();
    final expire = now.add(const Duration(hours: 3));

    final bossType = CoType.allPokedex().firstWhere(
      (c) => c.id == 'co_thi_ho',
      orElse: () => const CoType(
        id: 'co_thi_ho',
        name: 'Cò Thi Hộ (Sử Thi)',
        titleVi: 'Cò Vàng Kim - Trùm Sử Thi "Quyết Thi"',
        description: 'Áo cử nhân, Casio 580. Cực kỳ hiếm!',
        rarity: 'boss',
        baseCatchRate: 0.20,
        moveSpeed: 6.0,
        fleeRate: 0.45,
        exp: 200,
      ),
    );

    final eventSpawns = <ActiveSpawn>[];
    final countToDrop = count.clamp(1, 2);

    for (int i = 0; i < countToDrop; i++) {
      LatLng spawnPt;
      if (targetLocation != null && i == 0 && GeoUtils.isPointInPolygon(targetLocation, polygon)) {
        spawnPt = targetLocation;
      } else {
        double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
        for (final pt in polygon) {
          if (pt.latitude < minLat) minLat = pt.latitude;
          if (pt.latitude > maxLat) maxLat = pt.latitude;
          if (pt.longitude < minLng) minLng = pt.longitude;
          if (pt.longitude > maxLng) maxLng = pt.longitude;
        }
        LatLng candidate = campus.center;
        for (int att = 0; att < 40; att++) {
          final lat = minLat + random.nextDouble() * (maxLat - minLat);
          final lng = minLng + random.nextDouble() * (maxLng - minLng);
          if (GeoUtils.isPointInPolygon(LatLng(lat, lng), polygon)) {
            candidate = LatLng(lat, lng);
            break;
          }
        }
        spawnPt = candidate;
      }

      final spawnId = 'boss-event-${campusId}-${now.millisecondsSinceEpoch}-${i + 1}';
      final spawn = ActiveSpawn(
        id: spawnId,
        coTypeId: 'co_thi_ho',
        lat: spawnPt.latitude,
        lng: spawnPt.longitude,
        isActive: true,
        expiresAt: expire,
        coType: bossType,
        metadata: {
          'is_event_boss': true,
          'event_name': customTitle ?? 'Cò Trùm Sử Thi (Event Buổi Tối)',
          'dropped_at': now.toIso8601String(),
        },
      );
      eventSpawns.add(spawn);

      if (client != null) {
        try {
          await client.from('active_spawns').insert({
            'co_type_id': 'co_thi_ho',
            'geom': 'SRID=4326;POINT(${spawnPt.longitude} ${spawnPt.latitude})',
            'is_active': true,
            'expires_at': expire.toIso8601String(),
          });
        } catch (e) {
          debugPrint('[SpawnRepository] Insert event boss error: $e');
        }
      }
    }

    _localSpawns.insertAll(0, eventSpawns);
    return eventSpawns;
  }

  /// Xóa / Thu hồi 1 Cò chỉ định (Admin)
  Future<void> adminDeleteSpawn(String spawnId) async {
    _localSpawns.removeWhere((s) => s.id == spawnId);
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('active_spawns').update({'is_active': false}).eq('id', spawnId);
      } catch (e) {
        debugPrint('[SpawnRepository] Delete spawn error: $e');
      }
    }
  }

  /// Thống kê Trực quan Realtime (Catch Analytics Hôm Nay)
  Future<Map<String, dynamic>> getLiveCatchAnalytics() async {
    int totalToday = 0;
    int commonToday = 0;
    int rareToday = 0;
    int veryRareToday = 0;
    int bossToday = 0;

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final now = DateTime.now();
        final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
        final response = await client
            .from('user_catches')
            .select('co_type_id, caught_at')
            .gte('caught_at', startOfDay);

        final list = response as List;
        totalToday = list.length;
        for (final row in list) {
          final type = row['co_type_id'] as String?;
          if (type == 'co_thi_ho' || type == 'co_vang_kim') {
            bossToday++;
          } else if (type == 'co_chay_diem' || type == 'co_hong') {
            veryRareToday++;
          } else if (type == 'co_diem_danh_ho' || type == 'co_xam') {
            rareToday++;
          } else {
            commonToday++;
          }
        }
      } catch (e) {
        debugPrint('[SpawnRepository] Get catch analytics from Supabase failed: $e');
      }
    }

    // Nếu không có kết nối DB, đọc từ SharedPreferences lịch sử người dùng
    if (totalToday == 0) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final keys = prefs.getKeys().where((k) => k.startsWith('user_catch_history_'));
        for (final k in keys) {
          final list = prefs.getStringList(k) ?? [];
          for (final item in list) {
            try {
              final parsed = jsonDecode(item) as Map<String, dynamic>;
              final type = parsed['co_type_id'] as String?;
              totalToday++;
              if (type == 'co_thi_ho' || type == 'co_vang_kim') {
                bossToday++;
              } else if (type == 'co_chay_diem' || type == 'co_hong') {
                veryRareToday++;
              } else if (type == 'co_diem_danh_ho' || type == 'co_xam') {
                rareToday++;
              } else {
                commonToday++;
              }
            } catch (_) {}
          }
        }
      } catch (_) {}
    }

    return {
      'total_today': totalToday,
      'common_today': commonToday,
      'rare_today': rareToday,
      'very_rare_today': veryRareToday,
      'boss_today': bossToday,
    };
  }
}
