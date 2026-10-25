import 'package:flutter/foundation.dart';
import '../../core/config/supabase_client.dart';
import '../models/active_spawn.dart';
import '../models/co_type.dart';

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
        // First try the client view v_active_spawns
        final response = await client
            .from('v_active_spawns')
            .select()
            .eq('is_active', true);

        final list = (response as List)
            .map((item) => ActiveSpawn.fromJson(item as Map<String, dynamic>))
            .toList();

        if (list.isNotEmpty) {
          _localSpawns = list;
          return list;
        }
      } catch (e) {
        debugPrint('[SpawnRepository] Supabase query failed: $e. Using local seed.');
      }
    }

    return _localSpawns.where((s) => s.isActive).toList();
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

  /// Seed Spawns based on 120 Hoang Minh Thao, Da Nang (matches Part 1 SQL)
  static List<ActiveSpawn> _getSeedSpawns() {
    final now = DateTime.now();
    final expireTime = now.add(const Duration(hours: 12));

    const coTanSinhVien = CoType(
      id: 'co_tan_sinh_vien',
      name: 'Cò Tân Sinh Viên',
      titleVi: 'Chuyên viên mồi chài khóa mới',
      description: 'Lượn lờ phát tờ rơi, hướng dẫn linh tinh, dễ bắt.',
      rarity: 'common',
      baseCatchRate: 0.85,
      moveSpeed: 1.0,
    );

    const coChayDiem = CoType(
      id: 'co_chay_diem',
      name: 'Cò Chạy Điểm',
      titleVi: 'Thánh nâng điểm giả mạo',
      description: 'Hứa hẹn bao qua môn nhưng thực tế biến mất sau khi chuyển khoản.',
      rarity: 'rare',
      baseCatchRate: 0.55,
      moveSpeed: 2.2,
    );

    const coThiHo = CoType(
      id: 'co_thi_ho',
      name: 'Cò Thi Hộ',
      titleVi: 'Bậc thầy thi kèm',
      description: 'Đeo kính đen, mang nhiều thẻ SV giả, né tránh cực nhanh.',
      rarity: 'very_rare',
      baseCatchRate: 0.35,
      moveSpeed: 3.5,
    );

    const coChuaHocLai = CoType(
      id: 'co_chua_hoc_lai',
      name: 'Cò Chúa Nợ Môn',
      titleVi: 'Trùm cuối giảng đường',
      description: 'Boss huyền thoại xuất hiện ở sân cờ, đòi hỏi nhiều lần bao vây.',
      rarity: 'boss',
      baseCatchRate: 0.20,
      moveSpeed: 4.0,
    );

    return [
      // ==========================================
      // CƠ SỞ 03 QUANG TRUNG (Hải Châu, Đà Nẵng)
      // ==========================================
      // Cổng chính 03 Quang Trung
      ActiveSpawn(
        id: 'sp-qt-01',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074850,
        lng: 108.222850,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Sảnh chính & Thang máy Tòa nhà DTU
      ActiveSpawn(
        id: 'sp-qt-02',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074750,
        lng: 108.222650,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Căn-tin & Cà phê sinh viên
      ActiveSpawn(
        id: 'sp-qt-03',
        coTypeId: 'co_chay_diem',
        lat: 16.074600,
        lng: 108.222800,
        isActive: true,
        expiresAt: expireTime,
        coType: coChayDiem,
      ),
      // Thư viện số & Khu tự học
      ActiveSpawn(
        id: 'sp-qt-04',
        coTypeId: 'co_chay_diem',
        lat: 16.074900,
        lng: 108.222550,
        isActive: true,
        expiresAt: expireTime,
        coType: coChayDiem,
      ),
      // Phòng Lab / Hội trường thực hành
      ActiveSpawn(
        id: 'sp-qt-05',
        coTypeId: 'co_thi_ho',
        lat: 16.074650,
        lng: 108.222500,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Bãi giữ xe sinh viên
      ActiveSpawn(
        id: 'sp-qt-06',
        coTypeId: 'co_thi_ho',
        lat: 16.074550,
        lng: 108.222950,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Sân sảnh trung tâm (Boss Spawn 03 Quang Trung)
      ActiveSpawn(
        id: 'sp-qt-07',
        coTypeId: 'co_chua_hoc_lai',
        lat: 16.074720,
        lng: 108.222720,
        isActive: true,
        expiresAt: expireTime,
        coType: coChuaHocLai,
      ),

      // ==========================================
      // CƠ SỞ 120 HOÀNG MINH THẢO (Hòa Khánh Nam)
      // ==========================================
      // Sân trước & Cổng chính 120 Hoàng Minh Thảo
      ActiveSpawn(
        id: 'sp-01',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.060210,
        lng: 108.151740,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      ActiveSpawn(
        id: 'sp-02',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.060350,
        lng: 108.151910,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Nhà xe & Lối vào Căn-tin
      ActiveSpawn(
        id: 'sp-03',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.059950,
        lng: 108.151520,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      ActiveSpawn(
        id: 'sp-04',
        coTypeId: 'co_chay_diem',
        lat: 16.059810,
        lng: 108.151350,
        isActive: true,
        expiresAt: expireTime,
        coType: coChayDiem,
      ),
      // Khu giảng đường Khối A & Khối B
      ActiveSpawn(
        id: 'sp-05',
        coTypeId: 'co_chay_diem',
        lat: 16.060520,
        lng: 108.152050,
        isActive: true,
        expiresAt: expireTime,
        coType: coChayDiem,
      ),
      ActiveSpawn(
        id: 'sp-06',
        coTypeId: 'co_thi_ho',
        lat: 16.060750,
        lng: 108.151620,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Thư viện & Khu tự học
      ActiveSpawn(
        id: 'sp-07',
        coTypeId: 'co_thi_ho',
        lat: 16.060180,
        lng: 108.152210,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Sân bóng / Khu giáo dục thể chất
      ActiveSpawn(
        id: 'sp-08',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.059720,
        lng: 108.152450,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Sân trung tâm (Boss Spawn)
      ActiveSpawn(
        id: 'sp-09',
        coTypeId: 'co_chua_hoc_lai',
        lat: 16.060280,
        lng: 108.151820,
        isActive: true,
        expiresAt: expireTime,
        coType: coChuaHocLai,
      ),
    ];
  }
}
