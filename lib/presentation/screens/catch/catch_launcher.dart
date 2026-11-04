import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  final isAdmin = auth.profile.isAdmin;

  // Với sinh viên thông thường: Bắt buộc tuân thủ toàn bộ anti-cheat & geofence
  // Với Quản trị viên (Admin): Miễn trừ hoàn toàn để tự do kiểm thử và quản lý
  if (!isAdmin) {
    // 1. Kiểm tra GPS thực tế từ thiết bị (Tuyệt đối không cho bắt nếu chưa có GPS thật)
    if (!location.hasRealGpsFix) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Chưa xác định được vị trí GPS thực tế! Vui lòng cho phép quyền vị trí trên trình duyệt/điện thoại.'),
          backgroundColor: GameColors.warningRed,
        ),
      );
      return;
    }

    // 2. Anti-Cheat Check: Mock Location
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

    // 4. Daily Catch Cap Check (Tối đa 50 Cò/ngày)
    if (auth.isDailyCatchCapped) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Hôm nay bạn đã đạt giới hạn 50 Cò/ngày! Hãy quay lại vào ngày mai nhé.'),
          backgroundColor: GameColors.warningRed,
        ),
      );
      return;
    }

    // 5. Proximity Check: bán kính bắt 2.5m (bù trừ sai số GPS)
    if (!spawn.isCatchable) {
      final dist = spawn.distanceToUser != null
          ? GeoUtils.formatDistance(spawn.distanceToUser!)
          : 'xa';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Mục tiêu ở cách $dist. Cò đã xuất hiện trong tầm 5m, bạn hãy tiến lại gần trong bán kính 2.5m để bắt!',
          ),
          backgroundColor: GameColors.warningRed,
        ),
      );
      return;
    }
  }

  // Mở màn hình Minigame bắt Cò 2D
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CatchScreen(spawn: spawn)),
  );
}
