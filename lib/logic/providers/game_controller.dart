import '../../data/models/user_movement_log.dart';
import '../../data/services/anti_cheat_service.dart';

class GameController {
  final AntiCheatService _antiCheatService = AntiCheatService();
  
  // Lưu lại vị trí trước đó của người chơi để so sánh
  UserMovementLog? _lastMovementLog;

  // Trạng thái khóa bắt Cò
  bool isCaptureLocked = false;
  DateTime? lockUntilTime;

  /// Hàm được gọi mỗi khi người chơi di chuyển hoặc gửi tọa độ GPS mới
  bool processNewLocation(String userId, double lat, double lng) {
    // 1. Kiểm tra xem người chơi có đang trong thời gian bị khóa phạt không
    if (isCaptureLocked) {
      if (DateTime.now().isBefore(lockUntilTime!)) {
        print("Tài khoản đang bị khóa tương tác bắt Cò do gian lận!");
        return true; // Vẫn đang bị khóa
      } else {
        // Hết thời gian phạt -> Mở khóa
        isCaptureLocked = false;
        lockUntilTime = null;
      }
    }

    UserMovementLog currentLog = UserMovementLog(
      userId: userId,
      lat: lat,
      lng: lng,
      recordedAt: DateTime.now(),
    );

    // 2. Nếu có log trước đó, tiến hành kiểm tra vận tốc (Anti-Cheat)
    if (_lastMovementLog != null) {
      bool isCheating = _antiCheatService.checkTeleportation(_lastMovementLog!, currentLog);

      if (isCheating) {
        // Phát hiện dịch chuyển tức thời -> Kích hoạt khóa 5 phút (DoD)
        isCaptureLocked = true;
        lockUntilTime = DateTime.now().add(const Duration(minutes: 5));
        print("PHÁT HIỆN GIAN LẬN! Khóa tính năng bắt Cò trong 5 phút.");
        
        _lastMovementLog = currentLog;
        return true; // Bị phát hiện gian lận
      }
    }

    // 3. Nếu bình thường, cập nhật lại mốc vị trí cũ
    _lastMovementLog = currentLog;
    return false; // Bình thường, không gian lận
  }
}