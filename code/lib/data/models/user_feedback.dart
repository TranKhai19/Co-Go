class UserFeedback {
  final String id;
  final String? userId;
  final String studentId;
  final String displayName;
  final String category;
  final String message;
  final String userContactEmail;
  final String adminReplyEmail;
  final String? adminReply;
  final DateTime? adminRepliedAt;
  final String status; // 'pending', 'replied', 'resolved'
  final DateTime createdAt;

  const UserFeedback({
    required this.id,
    this.userId,
    required this.studentId,
    required this.displayName,
    required this.category,
    required this.message,
    required this.userContactEmail,
    this.adminReplyEmail = 'storkhunting@gmail.com',
    this.adminReply,
    this.adminRepliedAt,
    this.status = 'pending',
    required this.createdAt,
  });

  bool get isReplied => status == 'replied' || status == 'resolved';

  UserFeedback copyWith({
    String? id,
    String? userId,
    String? studentId,
    String? displayName,
    String? category,
    String? message,
    String? userContactEmail,
    String? adminReplyEmail,
    String? adminReply,
    DateTime? adminRepliedAt,
    String? status,
    DateTime? createdAt,
  }) {
    return UserFeedback(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      studentId: studentId ?? this.studentId,
      displayName: displayName ?? this.displayName,
      category: category ?? this.category,
      message: message ?? this.message,
      userContactEmail: userContactEmail ?? this.userContactEmail,
      adminReplyEmail: adminReplyEmail ?? this.adminReplyEmail,
      adminReply: adminReply ?? this.adminReply,
      adminRepliedAt: adminRepliedAt ?? this.adminRepliedAt,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'student_id': studentId,
        'display_name': displayName,
        'category': category,
        'message': message,
        'user_contact_email': userContactEmail,
        'admin_reply_email': adminReplyEmail,
        'admin_reply': adminReply,
        'admin_replied_at': adminRepliedAt?.toIso8601String(),
        'status': status,
        'created_at': createdAt.toIso8601String(),
      };

  factory UserFeedback.fromJson(Map<String, dynamic> json) {
    return UserFeedback(
      id: json['id'] as String? ?? 'DTU-${DateTime.now().millisecondsSinceEpoch % 100000}',
      userId: json['user_id'] as String?,
      studentId: json['student_id'] as String? ?? '',
      displayName: json['display_name'] as String? ?? 'Sinh viên DTU',
      category: json['category'] as String? ?? 'Góp ý chung',
      message: json['message'] as String? ?? '',
      userContactEmail: json['user_contact_email'] as String? ?? '',
      adminReplyEmail: json['admin_reply_email'] as String? ?? 'storkhunting@gmail.com',
      adminReply: json['admin_reply'] as String?,
      adminRepliedAt: json['admin_replied_at'] != null
          ? DateTime.tryParse(json['admin_replied_at'] as String)
          : null,
      status: json['status'] as String? ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

