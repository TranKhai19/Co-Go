import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:co_dtu/core/config/app_config.dart';
import 'package:co_dtu/core/utils/geo_utils.dart';
import 'package:co_dtu/data/models/co_type.dart';
import 'package:co_dtu/data/models/reward.dart';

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
    test('Verify 4 Co Types parameters', () {
      const coTanSinhVien = CoType(
        id: 'co_tan_sinh_vien',
        name: 'Cò Tân Sinh Viên',
        titleVi: 'Chuyên viên mồi chài khóa mới',
        description: 'Lượn lờ phát tờ rơi, hướng dẫn linh tinh, dễ bắt.',
        rarity: 'common',
        baseCatchRate: 0.85,
        moveSpeed: 1.0,
      );
      expect(coTanSinhVien.baseCatchRate, equals(0.85));
      expect(coTanSinhVien.moveSpeed, equals(1.0));

      const coBoss = CoType(
        id: 'co_chua_hoc_lai',
        name: 'Cò Chúa Nợ Môn',
        titleVi: 'Trùm cuối giảng đường',
        description: 'Boss huyền thoại',
        rarity: 'boss',
        baseCatchRate: 0.20,
        moveSpeed: 4.0,
      );
      expect(coBoss.baseCatchRate, equals(0.20));
      expect(coBoss.moveSpeed, equals(4.0));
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
}
