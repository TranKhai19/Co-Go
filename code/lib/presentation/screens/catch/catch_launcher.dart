import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/game_colors.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../data/models/active_spawn.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/location_provider.dart';
import 'catch_screen.dart';

/// Validates anti-cheat / geofence / radar rules and opens the CatchScreen.
/// Shared by the Map tab and the Mini game hub.
void tryOpenCatch(BuildContext context, WidgetRef ref, ActiveSpawn spawn) {
  final location = ref.read(locationProvider);
  final auth = ref.read(authProvider);
  final messenger = ScaffoldMessenger.of(context);

  // 1. Kiểm tra GPS thực tế từ thiết bị (Tuyệt đối không cho bắt nếu chưa có GPS thật)
  if (!location.hasRealGpsFix) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Chưa xác định được vị trí GPS thực tế! Vui lòng bật vị trí để bắt Cò.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 2. Anti-Cheat Check: Mock Location (chỉ áp dụng ở bản release)
  if (location.isMockLocation) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Phát hiện giả lập GPS (Mock Location)! Không thể bắt.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 3. Geofence Check: Rời khỏi khuôn viên trường (> 5m)
  if (location.isOutOfCampus) {
    final campusName = location.currentCampus?.name ?? 'cơ sở DTU';
    final distText = location.distanceToCampusCenter > 0
        ? ' (cách mép trường ${location.distanceToCampusCenter.toStringAsFixed(1)}m)'
        : '';
    messenger.showSnackBar(
      SnackBar(
        content: Text('Bạn đang ở ngoài $campusName$distText! Hãy vào trong khuôn viên trường để bắt Cò.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 4. KIỂM TRA ĐỒNG NHẤT CƠ SỞ (CAMPUS MATCH):
  // Bạn đang ở Quang Trung thì KHÔNG THỂ bắt Cò ở 120 Hoàng Minh Thảo và ngược lại!
  final userCampus = location.currentCampus ?? GeoUtils.getNearestCampus(location.currentPosition);
  final spawnCampus = GeoUtils.getNearestCampus(spawn.coordinates);
  if (userCampus.id != spawnCampus.id) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Chú Cò này đang ở ${spawnCampus.name}! Bạn đang ở ${userCampus.name}, không thể bắt từ xa.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 5. Daily Catch Cap Check (Tối đa 50 Cò/ngày)
  if (auth.isDailyCatchCapped) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Hôm nay bạn đã đạt giới hạn 50 Cò/ngày! Hãy quay lại vào ngày mai nhé.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 6. KIỂM TRA PHẠM VI BẮT NGHIÊM NGẶT (≤ 2.0m):
  // Cò hiển thị trong bán kính 5m nhưng CHỈ được phép bắt khi tiến lại gần trong phạm vi bắt (≤ 2.0m)
  final distance = GeoUtils.distanceMeters(location.currentPosition, spawn.coordinates);
  if (distance > AppConfig.maxCatchDistanceMeters) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Mục tiêu ở cách ${GeoUtils.formatDistance(distance)}. Hãy tiến lại gần trong phạm vi ${AppConfig.maxCatchDistanceMeters.toStringAsFixed(0)}m để bắt Cò!',
        ),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // Mở màn hình Minigame bắt Cò 2D
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CatchScreen(spawn: spawn)),
  );
}
