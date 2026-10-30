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

  // 1. Anti-Cheat Check: Mock Location
  if (location.isMockLocation) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Phát hiện giả lập GPS (Mock Location)! Không thể bắt.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 2. Geofence Check: Out of Campus (>250m)
  if (location.isOutOfCampus) {
    final campusName = location.currentCampus?.name ?? 'cơ sở DTU';
    messenger.showSnackBar(
      SnackBar(
        content: Text('Bạn đang ở ngoài $campusName! Hãy vào trường để bắt Cò.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 3. Daily Catch Cap Check (Tối đa 50 Cò/ngày)
  if (auth.isDailyCatchCapped) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Hôm nay bạn đã đạt giới hạn 50 Cò/ngày! Hãy quay lại vào ngày mai nhé.'),
        backgroundColor: GameColors.warningRed,
      ),
    );
    return;
  }

  // 4. Proximity Check: bán kính bắt 2.5m (bù trừ sai số GPS)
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

  // 5. Open 2D Catch Screen Mini-game
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CatchScreen(spawn: spawn)),
  );
}
