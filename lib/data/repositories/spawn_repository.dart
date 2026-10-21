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

    // Difficulty ladder: Tân Sinh Viên -> Điểm Danh Hộ -> Chạy Điểm -> Thi Hộ (boss)
    const coTanSinhVien = CoType(
      id: 'co_tan_sinh_vien',
      name: 'Cò Tân Sinh Viên',
      titleVi: 'Chuyên viên mồi chài khóa mới',
      description: 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn". Hay dừng lại xem bản đồ — dễ bắt.',
      rarity: 'common',
      baseCatchRate: 0.85,
      moveSpeed: 1.0,
    );

    const coDiemDanhHo = CoType(
      id: 'co_diem_danh_ho',
      name: 'Cò Điểm Danh Hộ',
      titleVi: 'Sát thủ quẹt thẻ MyDTU',
      description: 'Trùm hoodie, khẩu trang, cả chùm thẻ sinh viên. Lén lút men theo mép, nhắm lâu là bỏ chạy.',
      rarity: 'rare',
      baseCatchRate: 0.60,
      moveSpeed: 1.8,
    );

    const coChayDiem = CoType(
      id: 'co_chay_diem',
      name: 'Cò Chạy Điểm',
      titleVi: 'Thánh nâng điểm "uy tín 100%"',
      description: 'Vest xám, cặp hồ sơ, dép tổ ong. Lướt giật cục, đổi hướng liên tục — phải ném đón đầu.',
      rarity: 'very_rare',
      baseCatchRate: 0.35,
      moveSpeed: 2.8,
    );

    const coThiHo = CoType(
      id: 'co_thi_ho',
      name: 'Cò Thi Hộ',
      titleVi: 'Trùm cuối "QUYẾT THI"',
      description: 'Áo cử nhân, Casio 580, bút chì khổng lồ. Giáp giấy thi chặn cú ném thường, rải công thức làm hoa mắt.',
      rarity: 'boss',
      baseCatchRate: 0.15,
      moveSpeed: 4.0,
    );

    // Spawn rate distribution:
    // Cò xanh lá (55%) | Cò xanh biển (25%) | Cò đỏ (15%) | Cò tím (5%)
    return [
      // ==========================================
      // CƠ SỞ 03 QUANG TRUNG (Hải Châu, Đà Nẵng) - 10 Spawns
      // ==========================================
      // Cổng chính 03 Quang Trung (Xanh lá - 1)
      ActiveSpawn(
        id: 'sp-qt-01',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074850,
        lng: 108.222850,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Sảnh chính & Thang máy Tòa nhà DTU (Xanh lá - 2)
      ActiveSpawn(
        id: 'sp-qt-02',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074750,
        lng: 108.222650,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Căn-tin & Cà phê sinh viên (Xanh biển - 1)
      ActiveSpawn(
        id: 'sp-qt-03',
        coTypeId: 'co_diem_danh_ho',
        lat: 16.074600,
        lng: 108.222800,
        isActive: true,
        expiresAt: expireTime,
        coType: coDiemDanhHo,
      ),
      // Thư viện số & Khu tự học (Xanh lá - 3)
      ActiveSpawn(
        id: 'sp-qt-04',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074900,
        lng: 108.222550,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Phòng Lab / Hội trường thực hành (Xanh lá - 4)
      ActiveSpawn(
        id: 'sp-qt-05',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074650,
        lng: 108.222500,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Bãi giữ xe sinh viên (Xanh lá - 5)
      ActiveSpawn(
        id: 'sp-qt-06',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074550,
        lng: 108.222950,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Sân sảnh trung tâm (Boss Đỏ - 1)
      ActiveSpawn(
        id: 'sp-qt-07',
        coTypeId: 'co_thi_ho',
        lat: 16.074720,
        lng: 108.222720,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Khu tự học lầu 2 (Xanh biển - 2)
      ActiveSpawn(
        id: 'sp-qt-08',
        coTypeId: 'co_diem_danh_ho',
        lat: 16.074810,
        lng: 108.222610,
        isActive: true,
        expiresAt: expireTime,
        coType: coDiemDanhHo,
      ),
      // Cổng phụ đường Nguyễn Du (Xanh lá - 6)
      ActiveSpawn(
        id: 'sp-qt-09',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.074950,
        lng: 108.222750,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Góc ghế đá sinh viên (Tím - 1)
      ActiveSpawn(
        id: 'sp-qt-10',
        coTypeId: 'co_chay_diem',
        lat: 16.074630,
        lng: 108.222680,
        isActive: true,
        expiresAt: expireTime,
        coType: coChayDiem,
      ),

      // ==========================================
      // CƠ SỞ 120 HOÀNG MINH THẢO (Hòa Khánh Nam) - 10 Spawns
      // ==========================================
      // Sân trước & Cổng chính 120 Hoàng Minh Thảo (Xanh lá - 7)
      ActiveSpawn(
        id: 'sp-01',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.060210,
        lng: 108.151740,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Lối vào sảnh Tòa F (Xanh lá - 8)
      ActiveSpawn(
        id: 'sp-02',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.060350,
        lng: 108.151910,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Nhà xe & Lối vào Căn-tin (Xanh biển - 3)
      ActiveSpawn(
        id: 'sp-03',
        coTypeId: 'co_diem_danh_ho',
        lat: 16.059950,
        lng: 108.151520,
        isActive: true,
        expiresAt: expireTime,
        coType: coDiemDanhHo,
      ),
      // Khu Căn-tin sinh viên (Xanh lá - 9)
      ActiveSpawn(
        id: 'sp-04',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.059810,
        lng: 108.151350,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Khu giảng đường Khối A (Xanh biển - 4)
      ActiveSpawn(
        id: 'sp-05',
        coTypeId: 'co_diem_danh_ho',
        lat: 16.060520,
        lng: 108.152050,
        isActive: true,
        expiresAt: expireTime,
        coType: coDiemDanhHo,
      ),
      // Khu giảng đường Khối B (Xanh lá - 10)
      ActiveSpawn(
        id: 'sp-06',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.060750,
        lng: 108.151620,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Thư viện & Khu tự học (Xanh biển - 5)
      ActiveSpawn(
        id: 'sp-07',
        coTypeId: 'co_diem_danh_ho',
        lat: 16.060180,
        lng: 108.152210,
        isActive: true,
        expiresAt: expireTime,
        coType: coDiemDanhHo,
      ),
      // Sân bóng / Khu giáo dục thể chất (Xanh lá - 11)
      ActiveSpawn(
        id: 'sp-08',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.059720,
        lng: 108.152450,
        isActive: true,
        expiresAt: expireTime,
        coType: coTanSinhVien,
      ),
      // Sân trung tâm (Boss Đỏ - 2)
      ActiveSpawn(
        id: 'sp-09',
        coTypeId: 'co_thi_ho',
        lat: 16.060280,
        lng: 108.151820,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
      // Vườn tượng / Sân cờ (Boss Đỏ - 3)
      ActiveSpawn(
        id: 'sp-10',
        coTypeId: 'co_thi_ho',
        lat: 16.060410,
        lng: 108.151680,
        isActive: true,
        expiresAt: expireTime,
        coType: coThiHo,
      ),
    ];
  }
}
