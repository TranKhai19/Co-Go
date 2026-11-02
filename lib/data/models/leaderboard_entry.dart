class LeaderboardEntry {
  final int rank;
  final String userId;
  final String fullName;
  final String studentId;
  final int totalCatches;
  final int vouchersUnlocked;
  final String role;
  final String avatarUrl;
  final DateTime? createdAt;
  final bool isCurrentUser;

  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.fullName,
    required this.studentId,
    required this.totalCatches,
    this.vouchersUnlocked = 0,
    this.role = 'user',
    this.avatarUrl = 'assets/images/mascot/co_mascot.png',
    this.createdAt,
    this.isCurrentUser = false,
  });

  String get title {
    if (role == 'admin') return 'Quản Trị Viên DTU ⚡';
    if (totalCatches >= 25) return 'Vua Săn Cò DTU 👑';
    if (totalCatches >= 15) return 'Cao Thủ Rải Lưới 🎯';
    if (totalCatches >= 10) return 'Chuyên Gia Bắt Cò 🦅';
    if (totalCatches >= 5) return 'Thợ Săn Nhanh Nhẹn 🏃';
    if (totalCatches >= 1) return 'Thợ Săn Tập Sự 🎒';
    return 'Tân Thủ Nhập Môn 🐣';
  }

  LeaderboardEntry copyWith({
    int? rank,
    String? userId,
    String? fullName,
    String? studentId,
    int? totalCatches,
    int? vouchersUnlocked,
    String? role,
    String? avatarUrl,
    DateTime? createdAt,
    bool? isCurrentUser,
  }) {
    return LeaderboardEntry(
      rank: rank ?? this.rank,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      studentId: studentId ?? this.studentId,
      totalCatches: totalCatches ?? this.totalCatches,
      vouchersUnlocked: vouchersUnlocked ?? this.vouchersUnlocked,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt ?? this.createdAt,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
    );
  }

  factory LeaderboardEntry.fromJson(
    Map<String, dynamic> json, {
    int rank = 0,
    String? currentUserId,
  }) {
    final id = json['id']?.toString() ?? '';
    return LeaderboardEntry(
      rank: rank > 0 ? rank : ((json['rank'] as num?)?.toInt() ?? 0),
      userId: id,
      fullName: json['full_name'] as String? ?? 'Sinh viên DTU',
      studentId: json['student_id'] as String? ?? 'DTU-SV',
      totalCatches: (json['total_catches'] as num?)?.toInt() ?? 0,
      vouchersUnlocked: (json['vouchers_unlocked'] as num?)?.toInt() ?? 0,
      role: json['role'] as String? ?? 'user',
      avatarUrl: json['avatar_url'] as String? ?? 'assets/images/mascot/co_mascot.png',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      isCurrentUser: currentUserId != null && id.isNotEmpty && id == currentUserId,
    );
  }
}

