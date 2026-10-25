import 'dart:math';
import '../models/user_movement_log.dart';

class AntiCheatService {
  // Hàm tính khoảng cách giữa 2 điểm GPS (trả về đơn vị kilomet)
  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // Pi / 180
    double a = 0.5 - cos((lat2 - lat1) * p) / 2 + 
        cos(lat1 * p) * cos(lat2 * p) * 
        (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * R * asin... R = 6371 km
  }

  // Kiểm tra dịch chuyển tức thời (Teleportation Detection)
  bool checkTeleportation(UserMovementLog previousLog, UserMovementLog currentLog) {
    // 1. Tính quãng đường (km)
    double distance = calculateDistance(
      previousLog.lat, previousLog.lng, 
      currentLog.lat, currentLog.lng
    );

    // 2. Tính khoảng thời gian chênh lệch (giờ) từ Delta t
    double timeDifferenceInHours = currentLog.recordedAt
        .difference(previousLog.recordedAt)
        .inMilliseconds / 3600000.0;

    if (timeDifferenceInHours <= 0) return true; // Tránh lỗi chia cho 0 nếu trùng thời gian

    // 3. Tính vận tốc v = distance / time (km/h)
    double velocity = distance / timeDifferenceInHours;

    // 4. Nếu vận tốc vượt quá ngưỡng cho phép (ví dụ: 25 km/h) -> Gắn cờ gian lận (flagged)
    if (velocity > 25.0) {
      return true; // Bị phát hiện gian lận (Flagged)
    }
    
    return false; // Không gian lận
  }
}