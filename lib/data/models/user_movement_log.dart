class UserMovementLog {
  final String userId;
  final double lat;
  final double lng;
  final DateTime recordedAt;

  UserMovementLog({
    required this.userId,
    required this.lat,
    required this.lng,
    required this.recordedAt,
  });

  // Chuyển đổi dữ liệu sang dạng Map để lưu trữ (ví dụ vào SQLite hoặc gửi lên Server)
  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'lat': lat,
      'lng': lng,
      'recorded_at': recordedAt.toIso8601String(),
    };
  }
}