import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:co_dtu/core/config/app_config.dart';
import 'package:co_dtu/core/utils/geo_utils.dart';
import 'package:co_dtu/data/models/active_spawn.dart';
import 'package:co_dtu/data/models/co_type.dart';
import 'package:co_dtu/data/models/reward.dart';
import 'package:co_dtu/data/repositories/catch_repository.dart';
import 'package:co_dtu/data/repositories/spawn_repository.dart';
import 'package:co_dtu/logic/catch/co_behavior.dart';

void main() {
  group('Geofence & Location Validation', () {
    test('Campus center is within DTU campus 250m radius', () {
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campusCenter), isTrue);
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campusQuangTrung), isTrue);
    });

    test('03 Quang Trung coordinates and nearest campus detection', () {
      const at03QuangTrung = LatLng(16.07475, 108.22270);
      expect(GeoUtils.isWithinDTUCampus(at03QuangTrung), isTrue);

      final nearest = GeoUtils.getNearestCampus(at03QuangTrung);
      expect(nearest.id, equals('03_quang_trung'));
      expect(nearest.name, contains('Quang Trung'));
    });

    test('Location > 250m away from any campus center fails geofence', () {
      // 350m northeast of DTU 120 Hoang Minh Thao
      const outsidePoint = LatLng(16.06350, 108.15300);
      expect(GeoUtils.isWithinDTUCampus(outsidePoint), isFalse);

      // 1km away from 03 Quang Trung (Cau Song Han)
      const hanBridge = LatLng(16.07200, 108.23100);
      expect(GeoUtils.isWithinDTUCampus(hanBridge), isFalse);
    });

    test('Radar proximity calculation within 25m', () {
      const userPoint = LatLng(16.06015, 108.15180);
      // Spawn at Gate (~10m away)
      const gatePoint = LatLng(16.060210, 108.151740);
      expect(GeoUtils.isWithinRadarRange(userPoint, gatePoint), isTrue);

      // Spawn far away (~100m)
      const farPoint = LatLng(16.06100, 108.15250);
      expect(GeoUtils.isWithinRadarRange(userPoint, farPoint), isFalse);
    });

    test('CameraConstraint and LatLngBounds around Hoa Khanh Nam', () {
      final bounds = AppConfig.hoaKhanhNamBounds;
      expect(bounds.contains(AppConfig.campusHoangMinhThao), isTrue);

      // Verify bounds contain 250m perimeter points
      const northPerimeter = LatLng(16.06240, 108.15180);
      const southPerimeter = LatLng(16.05790, 108.15180);
      expect(bounds.contains(northPerimeter), isTrue);
      expect(bounds.contains(southPerimeter), isTrue);

      final constraint = CameraConstraint.containCenter(bounds: bounds);
      expect(constraint, isNotNull);
    });
  });

  group('Co Types & Physics Parameters', () {
    test('Verify 4 Co Types parameters & Sprite Assets', () {
      const coTanSinhVien = CoType(
        id: 'co_tan_sinh_vien',
        name: 'Cò Tân Sinh Viên',
        titleVi: 'Chuyên viên mồi chài khóa mới',
        description: 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn".',
        rarity: 'common',
        baseCatchRate: 0.85,
        moveSpeed: 1.0,
      );
      expect(coTanSinhVien.baseCatchRate, equals(0.85));
      expect(coTanSinhVien.moveSpeed, equals(1.0));
      expect(coTanSinhVien.spriteAsset, contains('co_tan_sinh_vien.png'));

      const coDiemDanh = CoType(
        id: 'co_diem_danh_ho',
        name: 'Cò Điểm Danh Hộ',
        titleVi: 'Sát thủ quẹt thẻ MyDTU',
        description: 'Trùm hoodie, khẩu trang, cả chùm thẻ sinh viên.',
        rarity: 'rare',
        baseCatchRate: 0.60,
        moveSpeed: 1.8,
      );
      expect(coDiemDanh.baseCatchRate, equals(0.60));
      expect(coDiemDanh.spriteAsset, contains('co_diem_danh_ho.png'));

      const coChayDiem = CoType(
        id: 'co_chay_diem',
        name: 'Cò Chạy Điểm',
        titleVi: 'Thánh nâng điểm "uy tín 100%"',
        description: 'Vest xám, cặp hồ sơ, dép tổ ong.',
        rarity: 'very_rare',
        baseCatchRate: 0.35,
        moveSpeed: 2.8,
      );
      expect(coChayDiem.baseCatchRate, equals(0.35));
      expect(coChayDiem.spriteAsset, contains('co_chay_diem.png'));

      const coBoss = CoType(
        id: 'co_thi_ho',
        name: 'Cò Thi Hộ',
        titleVi: 'Trùm cuối "QUYẾT THI"',
        description: 'Áo cử nhân, Casio 580, bút chì khổng lồ.',
        rarity: 'boss',
        baseCatchRate: 0.15,
        moveSpeed: 4.0,
      );
      expect(coBoss.baseCatchRate, equals(0.15));
      expect(coBoss.moveSpeed, equals(4.0));
      expect(coBoss.spriteAsset, contains('co_thi_ho.png'));
    });
  });

  group('Milestones & Reward Unlocks', () {
    test('Reward milestones unlock conditions', () {
      final rewards = RewardMilestone.defaultSeedRewards();
      final milkTeaReward = rewards.firstWhere((r) => r.voucherCode == 'DTU-MILKTEA-01');

      // Requires 3 catches
      expect(milkTeaReward.isUnlocked(2), isFalse);
      expect(milkTeaReward.isUnlocked(3), isTrue);
      expect(milkTeaReward.isUnlocked(5), isTrue);
    });
  });

  group('Spawn Distribution Ratio', () {
    test('Verify exact spawn percentages: 55% Green, 25% Blue, 15% Red, 5% Purple', () async {
      final repo = SpawnRepository();
      final spawns = await repo.fetchActiveSpawns();

      expect(spawns.length, equals(20));

      final greenCount = spawns.where((s) => s.coTypeId == 'co_tan_sinh_vien').length;
      final blueCount = spawns.where((s) => s.coTypeId == 'co_diem_danh_ho').length;
      final redCount = spawns.where((s) => s.coTypeId == 'co_thi_ho').length;
      final purpleCount = spawns.where((s) => s.coTypeId == 'co_chay_diem').length;

      expect(greenCount, equals(11)); // 11 / 20 = 55%
      expect(blueCount, equals(5));   // 5 / 20 = 25%
      expect(redCount, equals(3));    // 3 / 20 = 15%
      expect(purpleCount, equals(1)); // 1 / 20 = 5%

      expect(greenCount / spawns.length, closeTo(0.55, 0.001));
      expect(blueCount / spawns.length, closeTo(0.25, 0.001));
      expect(redCount / spawns.length, closeTo(0.15, 0.001));
      expect(purpleCount / spawns.length, closeTo(0.05, 0.001));
    });
  });

  group('Catch Mechanics & Minigame Validation', () {
    test('CatchRepository guarantees success when minigame is won', () async {
      final repo = CatchRepository();
      final testSpawn = ActiveSpawn(
        id: 'test_spawn_1',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.06015,
        lng: 108.15180,
        isActive: true,
        expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      );

      final result = await repo.catchCo(
        spawn: testSpawn,
        userLat: 16.06020,
        userLng: 108.15185,
        minigameWon: true,
      );

      expect(result.success, isTrue);
      expect(result.fled, isFalse);
      expect(result.coName, contains('Cò'));
    });

    test('Struggle pull force strictly increases with rarity', () {
      final common = CoBehavior.tanSinhVien;
      final rare = CoBehavior.diemDanhHo;
      final veryRare = CoBehavior.chayDiem;
      final boss = CoBehavior.thiHo;

      // Struggle pull force (meter drain per second) must increase strictly: Common < Rare < Very Rare < Boss
      expect(common.struggleStrength, lessThan(rare.struggleStrength));
      expect(rare.struggleStrength, lessThan(veryRare.struggleStrength));
      expect(veryRare.struggleStrength, lessThan(boss.struggleStrength));

      // Player tap gain should require more effort for rarer Cò: Common > Rare > Very Rare > Boss
      expect(common.playerTapGain, greaterThan(rare.playerTapGain));
      expect(rare.playerTapGain, greaterThan(veryRare.playerTapGain));
      expect(veryRare.playerTapGain, greaterThan(boss.playerTapGain));

      // Shake tension intensity increases with rarity: Common < Rare < Very Rare < Boss
      expect(common.shakeIntensity, lessThan(rare.shakeIntensity));
      expect(rare.shakeIntensity, lessThan(veryRare.shakeIntensity));
      expect(veryRare.shakeIntensity, lessThan(boss.shakeIntensity));
    });
  });
}

