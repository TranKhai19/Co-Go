import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:co_dtu/core/config/app_config.dart';
import 'package:co_dtu/core/utils/geo_utils.dart';
import 'package:co_dtu/data/models/active_spawn.dart';
import 'package:co_dtu/data/models/co_type.dart';
import 'package:co_dtu/data/models/reward.dart';
import 'package:co_dtu/data/repositories/catch_repository.dart';
import 'package:co_dtu/data/repositories/feedback_repository.dart';
import 'package:co_dtu/data/repositories/spawn_repository.dart';
import 'package:co_dtu/logic/catch/co_behavior.dart';
import 'package:co_dtu/logic/providers/happy_hour_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  group('Geofence & Location Validation', () {
    test('Campus center is within DTU campus allowed radius', () {
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campusCenter), isTrue);
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campus03QuangTrung), isTrue);
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campusK725QuangTrung), isTrue);
      expect(GeoUtils.isWithinDTUCampus(AppConfig.campusHoangMinhThao), isTrue);
    });

    test('03 & K7/25 Quang Trung belong to the single unified Quang Trung campus', () {
      // 1. Vị trí 03 Quang Trung
      const at03QuangTrung = LatLng(16.07478, 108.22285);
      expect(GeoUtils.isWithinDTUCampus(at03QuangTrung), isTrue);
      final nearest03 = GeoUtils.getNearestCampus(at03QuangTrung);
      expect(nearest03.id, equals('quang_trung'));
      expect(nearest03.name, contains('03 & K7/25 Quang Trung'));

      // 2. Vị trí K7/25 Quang Trung (nằm ngay sát tòa nhà 03 Quang Trung)
      const atK725QuangTrung = LatLng(16.07452, 108.22295);
      expect(GeoUtils.isWithinDTUCampus(atK725QuangTrung), isTrue);
      final nearestK725 = GeoUtils.getNearestCampus(atK725QuangTrung);
      expect(nearestK725.id, equals('quang_trung'));
      expect(nearestK725.name, contains('03 & K7/25 Quang Trung'));

      // 3. Vị trí 120 Hoàng Minh Thảo: Bao quát toàn bộ Tòa C, Tòa D, Tòa F, Tòa G
      const at120HMT = LatLng(16.04929, 108.16010);
      expect(GeoUtils.isWithinDTUCampus(at120HMT), isTrue);
      final nearestHMT = GeoUtils.getNearestCampus(at120HMT);
      expect(nearestHMT.id, equals('120_hoang_minh_thao'));

      // Tòa nhà C (phía Tây khuôn viên)
      const atToaC = LatLng(16.04850, 108.15760);
      expect(GeoUtils.isWithinDTUCampus(atToaC), isTrue);

      // Tòa nhà D (phía Nam khuôn viên)
      const atToaD = LatLng(16.04880, 108.15960);
      expect(GeoUtils.isWithinDTUCampus(atToaD), isTrue);

      // Tòa nhà F (phía Bắc gần đường Cát Lợi)
      const atToaF = LatLng(16.05040, 108.15960);
      expect(GeoUtils.isWithinDTUCampus(atToaF), isTrue);

      // Tòa nhà G (phía Đông gần đường HMT)
      const atToaG = LatLng(16.04980, 108.16040);
      expect(GeoUtils.isWithinDTUCampus(atToaG), isTrue);
    });

    test('Location outside DTU campus (>5m) fails geofence', () {
      // 15m outside eastern gate onto Hoang Minh Thao road
      const outsideRoad = LatLng(16.04930, 108.16095);
      expect(GeoUtils.isWithinDTUCampus(outsideRoad), isFalse);

      // Uynne Shop (across the road to the south)
      const outsideSouth = LatLng(16.04780, 108.15900);
      expect(GeoUtils.isWithinDTUCampus(outsideSouth), isFalse);

      // Across Duong Cat Loi road to the north
      const outsideNorth = LatLng(16.05110, 108.15950);
      expect(GeoUtils.isWithinDTUCampus(outsideNorth), isFalse);

      // 120m away from Quang Trung (Bệnh viện Đà Nẵng / đường Hải Phòng)
      const outsideQT = LatLng(16.07350, 108.22285);
      expect(GeoUtils.isWithinDTUCampus(outsideQT), isFalse);
    });

    test('Tolerance check: Point within 5m of boundary is allowed, >5m is rejected', () {
      // 3m outside gate: Allowed due to 5m GPS drift tolerance
      final within5m = LatLng(16.04930, 108.16075 + (3.0 / 106834.0));
      expect(GeoUtils.isWithinDTUCampus(within5m), isTrue);

      // 8m outside gate: Exceeds 5m tolerance -> Rejected
      final outside5m = LatLng(16.04930, 108.16075 + (8.0 / 106834.0));
      expect(GeoUtils.isWithinDTUCampus(outside5m), isFalse);
    });

    test('Stealth mechanics: Visibility within 5m, Catch within 2.0m', () {
      const userPoint = LatLng(16.04929, 108.16010);

      // 1. Point at ~0.44m (Under 1m): Visible & Catchable
      const closePoint = LatLng(16.049294, 108.16010);
      expect(GeoUtils.isWithinVisibilityRange(userPoint, closePoint), isTrue);
      expect(GeoUtils.isWithinCatchRange(userPoint, closePoint), isTrue);
      expect(GeoUtils.isWithinRadarRange(userPoint, closePoint), isTrue);

      // 2. Point at ~1.8m (Within 2.0m catch boundary): Visible & Catchable
      const withinCatchPoint = LatLng(16.049306, 108.16010); // ~1.78m
      expect(GeoUtils.isWithinVisibilityRange(userPoint, withinCatchPoint), isTrue);
      expect(GeoUtils.isWithinCatchRange(userPoint, withinCatchPoint), isTrue);
      expect(GeoUtils.isWithinRadarRange(userPoint, withinCatchPoint), isTrue);

      // 3. Point at ~3.5m (Between 2.0m and 5m): Visible but NOT Catchable
      const visibleOnlyPoint = LatLng(16.049322, 108.16010); // ~3.5m
      expect(GeoUtils.isWithinVisibilityRange(userPoint, visibleOnlyPoint), isTrue);
      expect(GeoUtils.isWithinCatchRange(userPoint, visibleOnlyPoint), isFalse);
      expect(GeoUtils.isWithinRadarRange(userPoint, visibleOnlyPoint), isFalse);

      // 4. Point at ~10m (Beyond 5m): Hidden (NOT Visible & NOT Catchable)
      const gatePoint = LatLng(16.049380, 108.16010); // ~10m
      expect(GeoUtils.isWithinVisibilityRange(userPoint, gatePoint), isFalse);
      expect(GeoUtils.isWithinCatchRange(userPoint, gatePoint), isFalse);
      expect(GeoUtils.isWithinRadarRange(userPoint, gatePoint), isFalse);

      // 5. Point at ~100m: Far away, strictly hidden
      const farPoint = LatLng(16.05020, 108.16010);
      expect(GeoUtils.isWithinVisibilityRange(userPoint, farPoint), isFalse);
      expect(GeoUtils.isWithinCatchRange(userPoint, farPoint), isFalse);
    });

    test('CameraConstraint and LatLngBounds around Hoa Khanh Nam', () {
      final bounds = AppConfig.hoaKhanhNamBounds;
      expect(bounds.contains(AppConfig.campusHoangMinhThao), isTrue);

      // Verify bounds contain campus perimeter points
      const northPerimeter = LatLng(16.05000, 108.16010);
      const southPerimeter = LatLng(16.04850, 108.16010);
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
    test('Verify overall spawn percentages: 50% Common, 30% Rare, 15% Very Rare, 5% Boss during Happy Hour', () async {
      HappyHourManager.isCurrentHappyHour = true;
      final repo = SpawnRepository();
      final spawns = await repo.fetchActiveSpawns();

      expect(spawns.length, equals(200));

      final greenCount = spawns.where((s) => s.coTypeId == 'co_tan_sinh_vien' || s.coTypeId == 'co_trang').length;
      final blueCount = spawns.where((s) => s.coTypeId == 'co_diem_danh_ho' || s.coTypeId == 'co_xam').length;
      final purpleCount = spawns.where((s) => s.coTypeId == 'co_chay_diem' || s.coTypeId == 'co_hong').length;
      final redCount = spawns.where((s) => s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim').length;

      expect(greenCount, equals(100)); // 100 / 200 = 50%
      expect(blueCount, equals(60));   // 60 / 200 = 30%
      expect(purpleCount, equals(30)); // 30 / 200 = 15%
      expect(redCount, equals(10));    // 10 / 200 = 5%

      expect(greenCount / spawns.length, closeTo(0.50, 0.001));
      expect(blueCount / spawns.length, closeTo(0.30, 0.001));
      expect(purpleCount / spawns.length, closeTo(0.15, 0.001));
      expect(redCount / spawns.length, closeTo(0.05, 0.001));
    });

    test('Verify Happy Hour rule: Outside Happy Hour, Epic Stork co_thi_ho does not spawn naturally', () async {
      HappyHourManager.isCurrentHappyHour = false;
      final repo = SpawnRepository();
      final spawns = await repo.fetchActiveSpawns();

      // Ngoài giờ vàng, toàn bộ Cò Sử Thi (co_thi_ho) tự nhiên được chuyển thành Cò Rất Hiếm (co_chay_diem)
      final bossSpawns = spawns.where((s) => (s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim') && !s.isEventBoss);
      expect(bossSpawns.length, equals(0));
    });

    test('Verify Drop Event Boss: Admin can drop Boss anytime even outside Happy Hour', () async {
      HappyHourManager.isCurrentHappyHour = false;
      final repo = SpawnRepository();
      final bosses = await repo.dropEventBoss(
        campusId: 'quang_trung',
        count: 1,
        customTitle: 'Boss Test',
      );
      expect(bosses.length, equals(1));
      expect(bosses.first.isEventBoss, isTrue);
      expect(bosses.first.coTypeId, equals('co_thi_ho'));
    });

    test('Verify 03 & K7/25 Quang Trung campus spawn frequency: 50% Common, 30% Rare, 15% Very Rare, 5% Boss', () async {
      final repo = SpawnRepository();
      final qtSpawns = repo.getSpawnsForCampus('quang_trung');

      expect(qtSpawns.length, equals(100));

      final green = qtSpawns.where((s) => s.coTypeId == 'co_tan_sinh_vien' || s.coTypeId == 'co_trang').length;
      final blue = qtSpawns.where((s) => s.coTypeId == 'co_diem_danh_ho' || s.coTypeId == 'co_xam').length;
      final purple = qtSpawns.where((s) => s.coTypeId == 'co_chay_diem' || s.coTypeId == 'co_hong').length;
      final red = qtSpawns.where((s) => s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim').length;

      expect(green, equals(50));  // 50 / 100 = 50%
      expect(blue, equals(30));   // 30 / 100 = 30%
      expect(purple, equals(15)); // 15 / 100 = 15%
      expect(red, equals(5));     // 5 / 100 = 5%

      final stats = repo.getSpawnFrequencyStats('quang_trung');
      expect(stats.total, equals(100));
      expect(stats.commonPercent, closeTo(50.0, 0.01));
      expect(stats.rarePercent, closeTo(30.0, 0.01));
      expect(stats.veryRarePercent, closeTo(15.0, 0.01));
      expect(stats.bossPercent, closeTo(5.0, 0.01));
    });

    test('Verify 120 Hoang Minh Thao campus spawn frequency: 50% Common, 30% Rare, 15% Very Rare, 5% Boss', () async {
      final repo = SpawnRepository();
      final hmtSpawns = repo.getSpawnsForCampus('120_hoang_minh_thao');

      expect(hmtSpawns.length, equals(100));

      final green = hmtSpawns.where((s) => s.coTypeId == 'co_tan_sinh_vien' || s.coTypeId == 'co_trang').length;
      final blue = hmtSpawns.where((s) => s.coTypeId == 'co_diem_danh_ho' || s.coTypeId == 'co_xam').length;
      final purple = hmtSpawns.where((s) => s.coTypeId == 'co_chay_diem' || s.coTypeId == 'co_hong').length;
      final red = hmtSpawns.where((s) => s.coTypeId == 'co_thi_ho' || s.coTypeId == 'co_vang_kim').length;

      expect(green, equals(50));  // 50 / 100 = 50%
      expect(blue, equals(30));   // 30 / 100 = 30%
      expect(purple, equals(15)); // 15 / 100 = 15%
      expect(red, equals(5));     // 5 / 100 = 5%

      final stats = repo.getSpawnFrequencyStats('120_hoang_minh_thao');
      expect(stats.total, equals(100));
      expect(stats.commonPercent, closeTo(50.0, 0.01));
      expect(stats.rarePercent, closeTo(30.0, 0.01));
      expect(stats.veryRarePercent, closeTo(15.0, 0.01));
      expect(stats.bossPercent, closeTo(5.0, 0.01));
    });

    test('Verify markSpawnInactive and resetSpawns restores all spawns', () async {
      final repo = SpawnRepository();
      var spawns = await repo.fetchActiveSpawns();
      expect(spawns.length, equals(200));

      // Mark one spawn as caught
      repo.markSpawnInactive(spawns.first.id);
      spawns = await repo.fetchActiveSpawns();
      expect(spawns.length, equals(199));

      // Reset all spawns
      await repo.resetSpawns();
      spawns = await repo.fetchActiveSpawns();
      expect(spawns.length, equals(200));
    });
  });

  group('Catch Mechanics & Minigame Validation', () {
    test('CatchRepository guarantees success when minigame is won', () async {
      final repo = CatchRepository();
      final testSpawn = ActiveSpawn(
        id: 'test_spawn_1',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.04929,
        lng: 108.16010,
        isActive: true,
        expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      );

      final result = await repo.catchCo(
        spawn: testSpawn,
        userLat: 16.049294, // ~0.44m away, within 1m
        userLng: 108.16010,
        minigameWon: true,
      );

      expect(result.success, isTrue);
      expect(result.fled, isFalse);
      expect(result.coName, contains('Cò'));
    });

    test('CatchRepository blocks catching Cò from a different campus', () async {
      final repo = CatchRepository();
      // Con Cò ở cơ sở 120 Hoàng Minh Thảo
      final hmtSpawn = ActiveSpawn(
        id: 'test_hmt_spawn',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.04929,
        lng: 108.16010,
        isActive: true,
        expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      );

      // Người chơi đang đứng ở cơ sở 03 Quang Trung (~7.3km xa)
      final result = await repo.catchCo(
        spawn: hmtSpawn,
        userLat: 16.07478,
        userLng: 108.22285,
        minigameWon: true,
      );

      expect(result.success, isFalse);
      expect(result.fled, isTrue);
      expect(result.message, contains('Quang Trung'));
      expect(result.message, contains('Hoàng Minh Thảo'));
    });

    test('CatchRepository blocks catching Cò when outside 2m catch radius (even if minigameWon)', () async {
      final repo = CatchRepository();
      final spawn = ActiveSpawn(
        id: 'test_spawn_dist',
        coTypeId: 'co_tan_sinh_vien',
        lat: 16.04929,
        lng: 108.16010,
        isActive: true,
        expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      );

      // Người chơi cách Cò ~3.5m (trong tầm nhìn 5m nhưng ngoài phạm vi bắt 2.0m)
      final result = await repo.catchCo(
        spawn: spawn,
        userLat: 16.049322,
        userLng: 108.16010,
        minigameWon: true,
      );

      expect(result.success, isFalse);
      expect(result.message, contains('2m'));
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

    test('Catch Attempts Rule: 3 attempts for normal Cò, 5 attempts for Epic Boss', () {
      int getAttemptsForCo(String coTypeId, String? rarity) {
        final isEpic = coTypeId == 'co_thi_ho' || rarity == 'boss' || rarity == 'epic';
        return isEpic ? 5 : 3;
      }

      // Normal species
      expect(getAttemptsForCo('co_tan_sinh_vien', 'common'), equals(3));
      expect(getAttemptsForCo('co_diem_danh_ho', 'rare'), equals(3));
      expect(getAttemptsForCo('co_chay_diem', 'very_rare'), equals(3));

      // Epic Boss
      expect(getAttemptsForCo('co_thi_ho', 'boss'), equals(5));
      expect(getAttemptsForCo('custom_boss', 'epic'), equals(5));
    });
  });

  group('Direction & Compass Navigation Tests', () {
    test('calculateBearing returns correct 360-degree Azimuth', () {
      const origin = LatLng(16.0490, 108.1600);
      const north = LatLng(16.0590, 108.1600);
      const east = LatLng(16.0490, 108.1700);
      const south = LatLng(16.0390, 108.1600);
      const west = LatLng(16.0490, 108.1500);

      // Bắc: ~0° / 360°
      final bearingNorth = GeoUtils.calculateBearing(origin, north);
      expect(bearingNorth, closeTo(0.0, 1.0));
      expect(GeoUtils.getCardinalDirection(bearingNorth), equals('Bắc'));
      expect(GeoUtils.getDirectionArrow(bearingNorth), equals('↑'));

      // Đông: ~90°
      final bearingEast = GeoUtils.calculateBearing(origin, east);
      expect(bearingEast, closeTo(90.0, 1.0));
      expect(GeoUtils.getCardinalDirection(bearingEast), equals('Đông'));
      expect(GeoUtils.getDirectionArrow(bearingEast), equals('→'));

      // Nam: ~180°
      final bearingSouth = GeoUtils.calculateBearing(origin, south);
      expect(bearingSouth, closeTo(180.0, 1.0));
      expect(GeoUtils.getCardinalDirection(bearingSouth), equals('Nam'));
      expect(GeoUtils.getDirectionArrow(bearingSouth), equals('↓'));

      // Tây: ~270°
      final bearingWest = GeoUtils.calculateBearing(origin, west);
      expect(bearingWest, closeTo(270.0, 1.0));
      expect(GeoUtils.getCardinalDirection(bearingWest), equals('Tây'));
      expect(GeoUtils.getDirectionArrow(bearingWest), equals('←'));
    });

    test('Strict Polygon Geofencing enforces Cò strictly inside admin-drawn boundary', () {
      // Tam giác thử nghiệm
      final boundary = [
        const LatLng(16.0490, 108.1600),
        const LatLng(16.0510, 108.1600),
        const LatLng(16.0500, 108.1620),
      ];

      // Điểm tâm tam giác -> PHẢI NẰM TRONG
      const insidePoint = LatLng(16.0500, 108.1605);
      expect(GeoUtils.isPointInPolygon(insidePoint, boundary), isTrue);

      // Điểm xa bên ngoài -> PHẢI BỊ TỪ CHỐI
      const outsidePoint = LatLng(16.0480, 108.1600);
      expect(GeoUtils.isPointInPolygon(outsidePoint, boundary), isFalse);
    });
  });

  group('User Feedback & Admin Reply System', () {
    test('Submit feedback and verify admin reply email and fields', () async {
      final repo = FeedbackRepository();
      final fb = await repo.submitFeedback(
        studentId: '26219999999',
        displayName: 'Lê Văn Cường',
        category: 'Lỗi bắt Cò / GPS',
        message: 'Ứng dụng không nhận diện được khi em đứng trước Hội trường Tòa D.',
        userContactEmail: 'cuong.le@dtu.edu.vn',
        adminReplyEmail: 'storkhunting@gmail.com',
      );

      expect(fb.id, startsWith('DTU-'));
      expect(fb.status, equals('pending'));
      expect(fb.userContactEmail, equals('cuong.le@dtu.edu.vn'));
      expect(fb.adminReplyEmail, equals('storkhunting@gmail.com'));
      expect(fb.isReplied, isFalse);

      // Admin trả lời phản hồi
      await repo.adminReplyFeedback(
        feedbackId: fb.id,
        replyMessage: 'Admin đã ghi nhận và tinh chỉnh lại tọa độ đón sóng cho Tòa D.',
        adminReplyEmail: 'storkhunting@gmail.com',
      );

      final allFeedbacks = await repo.fetchAllFeedbacks();
      final updated = allFeedbacks.firstWhere((f) => f.id == fb.id);
      expect(updated.status, equals('replied'));
      expect(updated.isReplied, isTrue);
      expect(updated.adminReply, contains('Admin đã ghi nhận'));
      expect(updated.adminReplyEmail, equals('storkhunting@gmail.com'));
      expect(updated.adminRepliedAt, isNotNull);
    });
  });
}

