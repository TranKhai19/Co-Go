class RewardMilestone {
  final String id;
  final String title;
  final String description;
  final int requiredCatches;
  final String voucherCode;
  final String category; // 'voucher' | 'item'
  final bool isClaimed;
  final bool isActive; // Cho phép Admin bật / tắt hiển thị cho người chơi
  final String? claimedBy;
  final DateTime? claimedAt;

  const RewardMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.requiredCatches,
    required this.voucherCode,
    this.category = 'voucher',
    this.isClaimed = false,
    this.isActive = true,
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
    String? category,
    bool? isClaimed,
    bool? isActive,
    String? claimedBy,
    DateTime? claimedAt,
  }) {
    return RewardMilestone(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      requiredCatches: requiredCatches ?? this.requiredCatches,
      voucherCode: voucherCode ?? this.voucherCode,
      category: category ?? this.category,
      isClaimed: isClaimed ?? this.isClaimed,
      isActive: isActive ?? this.isActive,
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
      category: (json['category'] as String?) ?? 'voucher',
      isClaimed: json['is_claimed'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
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
      'category': category,
      'is_claimed': isClaimed,
      'is_active': isActive,
      'claimed_by': claimedBy,
      'claimed_at': claimedAt?.toIso8601String(),
    };
  }

  static List<RewardMilestone> defaultSeedRewards() {
    return [
      // --- VOUCHERS ---
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000001',
        title: 'Trà Sữa Căn Tin Miễn Phí',
        description: 'Đổi 1 ly trà sữa trân châu full topping tại Căn-tin cơ sở Hòa Khánh Nam',
        requiredCatches: 3,
        voucherCode: 'DTU-MILKTEA-01',
        category: 'voucher',
      ),
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000002',
        title: 'Voucher Giảm 50% In Ấn Tài Liệu',
        description: 'Áp dụng cho đơn in bài thuyết trình hoặc đồ án tại tiệm in cổng trường',
        requiredCatches: 8,
        voucherCode: 'DTU-PRINT-50',
        category: 'voucher',
      ),
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000003',
        title: 'Cà Phê Muối DTU Coffee House',
        description: 'Tặng 01 ly cà phê muối thơm béo tiếp thêm năng lượng chạy deadline',
        requiredCatches: 12,
        voucherCode: 'DTU-COFFEE-SALT',
        category: 'voucher',
      ),
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000004',
        title: 'Voucher 20.000đ Suất Cơm Căn Tin',
        description: 'Giảm trực tiếp 20.000đ cho phần cơm trưa tại cơ sở Quang Trung hoặc Hòa Khánh',
        requiredCatches: 18,
        voucherCode: 'DTU-LUNCH-20K',
        category: 'voucher',
      ),
      const RewardMilestone(
        id: '11111111-0000-0000-0000-000000000005',
        title: 'Vé Giữ Xe Miễn Phí 1 Tháng',
        description: 'Áp dụng tại bãi đỗ xe sinh viên cơ sở Nam Cao hoặc Hòa Khánh Nam',
        requiredCatches: 25,
        voucherCode: 'DTU-PARKING-FREE',
        category: 'voucher',
      ),

      // --- VẬT PHẨM (ITEMS) ---
      const RewardMilestone(
        id: '22222222-0000-0000-0000-000000000001',
        title: 'Móc Khóa Bắt Cò DTU Limited',
        description: 'Móc khóa Acrylic hình bé Cò DTU phiên bản giới hạn kỷ niệm mùa giải',
        requiredCatches: 15,
        voucherCode: 'DTU-KEYRING-99',
        category: 'item',
      ),
      const RewardMilestone(
        id: '22222222-0000-0000-0000-000000000002',
        title: 'Set Sticker Hologram Cò Go DTU',
        description: 'Trọn bộ 8 sticker chống nước dán laptop, điện thoại, nón bảo hiểm cực chất',
        requiredCatches: 10,
        voucherCode: 'DTU-STICKER-HOLO',
        category: 'item',
      ),
      const RewardMilestone(
        id: '22222222-0000-0000-0000-000000000003',
        title: 'Bình Giữ Nhiệt DTU Inox 500ml',
        description: 'Bình inox 304 giữ nhiệt 12h in logo Cò Go DTU siêu xịn sò',
        requiredCatches: 35,
        voucherCode: 'DTU-BOTTLE-INOX',
        category: 'item',
      ),
      const RewardMilestone(
        id: '22222222-0000-0000-0000-000000000004',
        title: 'Áo Thun Cò Go Champion Edition',
        description: 'Áo thun cotton 100% form rộng dành riêng cho thợ săn Cò DTU xuất sắc',
        requiredCatches: 50,
        voucherCode: 'DTU-SHIRT-CHAMP',
        category: 'item',
      ),
    ];
  }
}
