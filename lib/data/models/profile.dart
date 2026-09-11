class UserProfile {
  final String id;
  final String studentId;
  final String fullName;
  final int totalCatches;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.studentId,
    required this.fullName,
    this.totalCatches = 0,
    required this.createdAt,
  });

  UserProfile copyWith({
    String? id,
    String? studentId,
    String? fullName,
    int? totalCatches,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      fullName: fullName ?? this.fullName,
      totalCatches: totalCatches ?? this.totalCatches,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      studentId: json['student_id'] as String? ?? 'DTU-SV-01',
      fullName: json['full_name'] as String? ?? 'Sinh viên DTU',
      totalCatches: (json['total_catches'] as num?)?.toInt() ?? 0,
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
    };
  }

  // Factory demo profile for local testing
  factory UserProfile.mockDTUStudent() {
    return UserProfile(
      id: '00000000-0000-0000-0000-000000000001',
      studentId: 'DTU-27211234567',
      fullName: 'Nguyễn Văn Tân (K28 CNTT)',
      totalCatches: 4,
      createdAt: DateTime.now(),
    );
  }
}
