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

  /// Filter spawns for a specific campus by ID ('03_quang_trung' or '120_hoang_minh_thao')
  List<ActiveSpawn> getSpawnsForCampus(String campusId, {bool activeOnly = true}) {
    final spawns = activeOnly ? _localSpawns.where((s) => s.isActive) : _localSpawns;
    if (campusId == '03_quang_trung' || campusId == 'quang_trung') {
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
    // CƠ SỞ 03 QUANG TRUNG (Hải Châu, Đà Nẵng)
    // =========================================================================
    final quangTrungLandmarks = [
      AppConfig.campusQuangTrung, // Center (16.07475, 108.22270)
      const LatLng(16.074850, 108.222850), // Cổng chính 03 Quang Trung
      const LatLng(16.074750, 108.222650), // Sảnh chính & Thang máy
      const LatLng(16.074900, 108.222550), // Thư viện số DTU & Không gian Đọc
      const LatLng(16.074650, 108.222500), // Khu phòng máy IT & Lab Tầng 3
      const LatLng(16.074550, 108.222950), // Bãi giữ xe sinh viên
      const LatLng(16.074950, 108.222750), // Cổng phụ đường Nguyễn Du
      const LatLng(16.074600, 108.222800), // Căn-tin & Cà phê sinh viên
      const LatLng(16.074720, 108.222620), // Hội trường lớn A
      const LatLng(16.074780, 108.222880), // Giảng đường G301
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
  /// Includes spawns directly at distance <= 1m around center and key landmarks
  /// so players on GPS within 1m can catch them immediately!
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

    // 1. Spawns immediately at center within < 1.0m catch radius (distance < 1.0m)
    points.add(center); // 0.0m
    points.add(LatLng(center.latitude + 0.35 * latPerMeter, center.longitude + 0.30 * lngPerMeter)); // ~0.46m
    points.add(LatLng(center.latitude - 0.40 * latPerMeter, center.longitude + 0.35 * lngPerMeter)); // ~0.53m
    points.add(LatLng(center.latitude + 0.30 * latPerMeter, center.longitude - 0.45 * lngPerMeter)); // ~0.54m
    points.add(LatLng(center.latitude - 0.45 * latPerMeter, center.longitude - 0.40 * lngPerMeter)); // ~0.60m
    points.add(LatLng(center.latitude + 0.55 * latPerMeter, center.longitude - 0.30 * lngPerMeter)); // ~0.63m
    points.add(LatLng(center.latitude - 0.20 * latPerMeter, center.longitude + 0.65 * lngPerMeter)); // ~0.68m
    points.add(LatLng(center.latitude + 0.50 * latPerMeter, center.longitude + 0.50 * lngPerMeter)); // ~0.71m

    // 2. Spawns in the 5m visibility zone around center (1.5m to 4.5m)
    // Cò đã xuất hiện trong tầm nhìn 5m, người chơi tiến lại gần < 1m là bắt được
    points.add(LatLng(center.latitude + 1.5 * latPerMeter, center.longitude + 1.2 * lngPerMeter)); // ~1.9m
    points.add(LatLng(center.latitude - 2.0 * latPerMeter, center.longitude + 1.5 * lngPerMeter)); // ~2.5m
    points.add(LatLng(center.latitude + 1.8 * latPerMeter, center.longitude - 2.6 * lngPerMeter)); // ~3.2m
    points.add(LatLng(center.latitude - 3.0 * latPerMeter, center.longitude - 2.5 * lngPerMeter)); // ~3.9m
    points.add(LatLng(center.latitude + 2.5 * latPerMeter, center.longitude + 3.5 * lngPerMeter)); // ~4.3m

    // 3. Add each landmark with immediate (< 1m) and close points (< 5m)
    for (final lm in landmarks) {
      points.add(lm); // 0.0m at landmark
      points.add(LatLng(lm.latitude + 0.40 * latPerMeter, lm.longitude + 0.30 * lngPerMeter)); // ~0.5m
      points.add(LatLng(lm.latitude - 1.80 * latPerMeter, lm.longitude + 1.50 * lngPerMeter)); // ~2.3m
    }

    // 3. Complete the list up to 100 points across campus walkways (all within 250m)
    int step = 0;
    while (points.length < 100) {
      final lm = landmarks[step % landmarks.length];
      final angle = (step * 137.5) * (math.pi / 180.0);
      final radiusMeters = 1.2 + (step % 14) * 2.8; // Radius from 1.2m to ~40m
      final dLat = radiusMeters * math.cos(angle) * latPerMeter;
      final dLng = radiusMeters * math.sin(angle) * lngPerMeter;
      points.add(LatLng(lm.latitude + dLat, lm.longitude + dLng));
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
