import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../models/active_spawn.dart';
import '../models/co_type.dart';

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

  SpawnRepository() {
    _localSpawns = _getSeedSpawns();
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
          // Check if Supabase contains spawns for both campuses
          // 03 Quang Trung is ~16.07475, 120 Hoang Minh Thao is ~16.06015
          final hasQuangTrung = list.any((s) => s.lat > 16.07);
          final hasHoangMinhThao = list.any((s) => s.lat < 16.07);

          final seedSpawns = _getSeedSpawns();
          final seedQt = seedSpawns.where((s) => s.lat > 16.07);
          final seedHmt = seedSpawns.where((s) => s.lat < 16.07);

          final List<ActiveSpawn> merged = [];

          // 03 Quang Trung
          if (hasQuangTrung) {
            merged.addAll(list.where((s) => s.lat > 16.07));
          } else {
            // Keep all 20 balanced seed spawns for 03 Quang Trung
            merged.addAll(seedQt);
          }

          // 120 Hoang Minh Thao
          if (hasHoangMinhThao) {
            merged.addAll(list.where((s) => s.lat < 16.07));
          } else {
            merged.addAll(seedHmt);
          }

          // Preserve any inactive state marked locally
          final inactiveIds =
              _localSpawns.where((s) => !s.isActive).map((s) => s.id).toSet();
          _localSpawns = merged.map((s) {
            if (inactiveIds.contains(s.id)) {
              return s.copyWith(isActive: false);
            }
            return s;
          }).toList();

          return _localSpawns.where((s) => s.isActive).toList();
        }
      } catch (e) {
        debugPrint('[SpawnRepository] Supabase query failed: $e. Using local seed.');
      }
    }

    return _localSpawns.where((s) => s.isActive).toList();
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

  /// Mark spawn as caught/inactive locally
  void markSpawnInactive(String spawnId) {
    _localSpawns = _localSpawns.map((s) {
      if (s.id == spawnId) {
        return s.copyWith(isActive: false);
      }
      return s;
    }).toList();
  }

  /// Reset all spawns to active (both local seed & Supabase if connected)
  Future<void> resetSpawns() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('spawns').update({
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
  /// 55% Phổ thông (Trắng), 28% Hiếm (Xám), 14% Rất hiếm (Hồng), 3% Sử thi / Boss (Vàng Kim)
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
    // CƠ SỞ 03 & K7/25 QUANG TRUNG (Hải Châu, Đà Nẵng - Cùng 1 cơ sở)
    // =========================================================================
    final quangTrungLandmarks = [
      AppConfig.campus03QuangTrung, // Tòa nhà 03 Quang Trung (16.07475, 108.22270)
      AppConfig.campusK725QuangTrung, // Khối nhà K7/25 Quang Trung (16.07460, 108.21900)
      const LatLng(16.074850, 108.222850), // Cổng chính 03 Quang Trung
      const LatLng(16.074750, 108.222650), // Sảnh chính 03 Quang Trung
      const LatLng(16.074650, 108.219150), // Cổng vào hẻm K7/25 Quang Trung
      const LatLng(16.074550, 108.218850), // Ban Đào tạo & Khối phòng học K7/25
      const LatLng(16.074900, 108.222550), // Thư viện số DTU 03 Quang Trung
      const LatLng(16.074600, 108.222800), // Căn-tin sinh viên Quang Trung
      const LatLng(16.074720, 108.222620), // Hội trường lớn A
      const LatLng(16.074700, 108.220850), // Trục hành lang kết nối Quang Trung
    ];

    final quangTrungSpawns = _buildCampusSpawns(
      prefix: 'sp-qt',
      center: AppConfig.campusQuangTrung,
      expireTime: expireTime,
      coCommon: coTanSinhVien,
      coRare: coDiemDanhHo,
      coVeryRare: coChayDiem,
      coBoss: coThiHo,
      landmarks: quangTrungLandmarks,
    );

    // =========================================================================
    // CƠ SỞ 120 HOÀNG MINH THẢO (Hòa Khánh Nam, Liên Chiểu, Đà Nẵng)
    // =========================================================================
    final hoangMinhThaoLandmarks = [
      AppConfig.campusHoangMinhThao, // Center (16.06015, 108.15180)
      const LatLng(16.060210, 108.151740), // Cổng chính 120 HMT
      const LatLng(16.060350, 108.151910), // Sảnh Tòa F
      const LatLng(16.059810, 108.151350), // Căn-tin sinh viên
      const LatLng(16.060750, 108.151620), // Giảng đường Khối B
      const LatLng(16.060520, 108.152050), // Giảng đường Khối A
      const LatLng(16.060180, 108.152210), // Thư viện Tòa F
      const LatLng(16.059720, 108.152450), // Sân bóng / GDTC
      const LatLng(16.060280, 108.151820), // Sân trung tâm
      const LatLng(16.060410, 108.151680), // Vườn tượng & Sân cờ
    ];

    final hoangMinhThaoSpawns = _buildCampusSpawns(
      prefix: 'sp-hmt',
      center: AppConfig.campusHoangMinhThao,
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
  /// - 55 Common (55%)
  /// - 28 Rare (28%)
  /// - 14 Very Rare (14%)
  /// - 3 Boss / Sử thi (3%)
  ///
  /// Natural campus distribution:
  /// - Spawns are spaced comfortably across campus zones (15m - 230m).
  /// - At the center start point: exactly 1 catchable stork (<= 2.0m) and 1 nearby visible stork (~3.8m).
  /// - Exactly 1 stork per landmark.
  /// - Remaining ~88 storks are dispersed across walking corridors, courtyards, and campus rings
  ///   using a phyllotaxis / golden-angle distribution (step * 137.5 deg) with a min distance separation
  ///   of 15m - 30m, avoiding dense clustering or overlapping markers.
  static List<ActiveSpawn> _buildCampusSpawns({
    required String prefix,
    required LatLng center,
    required DateTime expireTime,
    required CoType coCommon,
    required CoType coRare,
    required CoType coVeryRare,
    required CoType coBoss,
    required List<LatLng> landmarks,
  }) {
    final spawns = <ActiveSpawn>[];
    const latPerMeter = 0.00000898;
    const lngPerMeter = 0.00000936;

    final points = <LatLng>[];

    // 1. Starting spot around center:
    // Only 2 storks here (1 directly catchable at 1.2m, 1 visible in fog-of-war at 3.8m).
    // This avoids crowding the screen when player opens the app!
    points.add(LatLng(center.latitude + 0.9 * latPerMeter, center.longitude + 0.8 * lngPerMeter)); // ~1.2m (Catchable)
    points.add(LatLng(center.latitude - 2.5 * latPerMeter, center.longitude + 2.8 * lngPerMeter)); // ~3.8m (Visible in 5m radius)

    // 2. Exactly 1 spawn at each major landmark (spaced out across the campus facilities)
    // Landmarks are distributed across buildings, cafeterias, libraries, parking, etc.
    for (int i = 0; i < landmarks.length; i++) {
      final lm = landmarks[i];
      // Offset slightly (1.5m) so it's not strictly on the geometric coordinate
      final offsetAngle = (i * 36.0) * (math.pi / 180.0);
      final dLat = 1.5 * math.cos(offsetAngle) * latPerMeter;
      final dLng = 1.5 * math.sin(offsetAngle) * lngPerMeter;
      points.add(LatLng(lm.latitude + dLat, lm.longitude + dLng));
    }

    // 3. Disperse remaining storks (~88 storks) evenly throughout the campus geofence (15m to 235m)
    // Using a golden-angle spiral (137.5077 degrees) ensuring points are separated and do not cluster.
    int step = 0;
    while (points.length < 100) {
      // Golden angle rotation
      final angle = (step * 137.5077) * (math.pi / 180.0);

      // Distribute radius from 18m out to 230m across concentric bands
      // Band indexing spreads spawns across inner court, middle corridors, outer perimeter
      final bandIndex = step % 8; 
      final baseRadius = 18.0 + (bandIndex * 28.0); // 18m đến 214m
      final jitter = ((step * 5) % 15) - 7.0; // +/- 7m jitter
      final radiusMeters = math.min(240.0, math.max(15.0, baseRadius + jitter));

      final dLat = radiusMeters * math.cos(angle) * latPerMeter;
      final dLng = radiusMeters * math.sin(angle) * lngPerMeter;
      points.add(LatLng(center.latitude + dLat, center.longitude + dLng));
      step++;
    }

    // Assign types strictly following the Balancing Sheet:
    // - 55 Common (index 0..54)   -> 55%
    // - 28 Rare (index 55..82)     -> 28%
    // - 14 Very Rare (index 83..96)-> 14%
    // - 3 Boss / Sử thi (index 97..99) -> 3%
    // Total = 100 spawns
    for (int i = 0; i < 100; i++) {
      final idNum = (i + 1).toString().padLeft(3, '0');
      final id = '$prefix-$idNum';
      final pt = points[i];

      CoType type;
      if (i < 55) {
        type = coCommon;
      } else if (i < 55 + 28) {
        type = coRare;
      } else if (i < 55 + 28 + 14) {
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
}
