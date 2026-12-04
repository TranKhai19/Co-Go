class RewardMilestone {
  final String id;
  final String title;
  final String description;
  final int requiredCatches;
  final String voucherCode;
  final bool isClaimed;
  final String? claimedBy;
  final DateTime? claimedAt;

  const RewardMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.requiredCatches,
    required this.voucherCode,
    this.isClaimed = false,
    this.claimedBy,
    this.claimedAt,
  });

  bool isUnlocked(int currentCatches) => currentCatches >= requiredCatches;

  RewardMilestone copyWith({
    String? id,
    String? title,
    String? description,
    int? requiredCatches,
    String? voucherCode,
    bool? isClaimed,
    String? claimedBy,
    DateTime? claimedAt,
  }) {
    return RewardMilestone(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      requiredCatches: requiredCatches ?? this.requiredCatches,
      voucherCode: voucherCode ?? this.voucherCode,
      isClaimed: isClaimed ?? this.isClaimed,
      claimedBy: claimedBy ?? this.claimedBy,
      claimedAt: claimedAt ?? this.claimedAt,
    );
  }

  factory RewardMilestone.fromJson(Map<String, dynamic> json) {
    return RewardMilestone(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      requiredCatches: (json['required_catches'] as num).toInt(),
      voucherCode: json['voucher_code'] as String,
      isClaimed: json['is_claimed'] as bool? ?? false,
      claimedBy: json['claimed_by'] as String?,
      claimedAt: json['claimed_at'] != null
          ? DateTime.tryParse(json['claimed_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'required_catches': requiredCatches,
      'voucher_code': voucherCode,
      'is_claimed': isClaimed,
      'claimed_by': claimedBy,
      'claimed_at': claimedAt?.toIso8601String(),
    };
  }

  static List<RewardMilestone> defaultSeedRewards() {
    return [
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000001',
        title: 'Trà Sữa Căn Tin Miễn Phí',
        description: 'Đổi 1 ly trà sữa trân châu tại Căn-tin cơ sở Hòa Khánh Nam',
        requiredCatches: 3,
        voucherCode: 'DTU-MILKTEA-01',
      ),
      const RewardMilestone(
        id: '22222222-0000-0000-0000-000000000002',
        title: 'Voucher Giảm 50% In Ấn Tài Liệu',
        description: 'Áp dụng tại tiệm in cổng trường 120 Hoàng Minh Thảo',
        requiredCatches: 7,
        voucherCode: 'DTU-PRINT-50',
      ),
      const RewardMilestone(
        id: '33333333-0000-0000-0000-000000000003',
        title: 'Móc Khóa Bắt Cò DTU Limited',
        description: 'Nhận trực tiếp tại văn phòng Đoàn/Hội sinh viên',
        requiredCatches: 15,
        voucherCode: 'DTU-KEYRING-99',
      ),
    ];
  }
}
