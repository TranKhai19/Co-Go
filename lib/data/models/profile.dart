class UserProfile {
  final String id;
  final String studentId;
  final String fullName;
  final int totalCatches;
  final String role; // 'user' hoặc 'admin'
  final String avatarUrl;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.studentId,
    required this.fullName,
    this.totalCatches = 0,
    this.role = 'user',
    this.avatarUrl = 'assets/images/mascot/co_mascot.png',
    required this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  String get displayName => fullName;
  String get email => studentId.contains('@') ? studentId : '$studentId@dtu.edu.vn';

  UserProfile copyWith({
    String? id,
    String? studentId,
    String? fullName,
    int? totalCatches,
    String? role,
    String? avatarUrl,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      fullName: fullName ?? this.fullName,
      totalCatches: totalCatches ?? this.totalCatches,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      studentId: json['student_id'] as String? ?? 'DTU-SV-01',
      fullName: json['full_name'] as String? ?? 'Sinh viên DTU',
      totalCatches: (json['total_catches'] as num?)?.toInt() ?? 0,
      role: json['role'] as String? ?? 'user',
      avatarUrl: json['avatar_url'] as String? ?? 'assets/images/mascot/co_mascot.png',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'full_name': fullName,
      'total_catches': totalCatches,
      'role': role,
      'avatar_url': avatarUrl,
    };
  }

  // Factory demo profile for local testing
  factory UserProfile.mockDTUStudent() {
    return UserProfile(
      id: '00000000-0000-0000-0000-000000000001',
      studentId: 'DTU-27211234567',
      fullName: 'Nguyễn Văn Tân (K28 CNTT)',
      totalCatches: 4,
      role: 'user',
      avatarUrl: 'assets/images/mascot/co_mascot.png',
      createdAt: DateTime.now(),
    );
  }

  // Factory demo admin profile
  factory UserProfile.mockDTUAdmin() {
    return UserProfile(
      id: '00000000-0000-0000-0000-000000000000',
      studentId: 'ADMIN-DTU-01',
      fullName: 'Trần Duy Khải (Quản Trị Viên)',
      totalCatches: 99,
      role: 'admin',
      avatarUrl: 'assets/images/logo/co_go_logo_square.png',
      createdAt: DateTime.now(),
    );
  }
}
