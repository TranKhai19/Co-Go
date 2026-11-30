class CoType {
  final String id;
  final String name;
  final String titleVi;
  final String description;
  final String rarity; // common, rare, very_rare, boss
  final double baseCatchRate; // 0.05 to 1.00
  final double moveSpeed; // 1.0 to 6.0
  final double fleeRate; // 0.1 to 0.45
  final int exp; // 10 to 200
  final String? spriteSvg;
  final int cp;
  final List<String> attributes;

  const CoType({
    required this.id,
    required this.name,
    required this.titleVi,
    required this.description,
    required this.rarity,
    required this.baseCatchRate,
    this.moveSpeed = 1.0,
    this.fleeRate = 0.1,
    this.exp = 10,
    this.spriteSvg,
    this.cp = 200,
    this.attributes = const ['⚡ Tốc độ cao', '🎓 Thông minh'],
  });

  /// Bundled 3D sprite for this Cò (see assets/images/co/).
  String get spriteAsset => spriteAssetFor(id, rarity);

  /// Tên độ hiếm hiển thị tiếng Việt
  String get rarityVi {
    switch (rarity) {
      case 'boss':
        return 'Sử thi / Boss';
      case 'very_rare':
        return 'Rất hiếm';
      case 'rare':
        return 'Hiếm';
      default:
        return 'Phổ thông';
    }
  }

  /// Whether the source artwork faces right (used to flip the sprite toward its velocity).
  bool get spriteFacesRight => id == 'co_tan_sinh_vien' || id == 'co_trang';

  static String spriteAssetFor(String id, [String? rarity]) {
    const known = {
      'co_tan_sinh_vien',
      'co_diem_danh_ho',
      'co_chay_diem',
      'co_thi_ho',
    };
    if (known.contains(id)) return 'assets/images/co/$id.png';
    switch (rarity) {
      case 'boss':
        return 'assets/images/co/co_thi_ho.png';
      case 'very_rare':
        return 'assets/images/co/co_chay_diem.png';
      case 'rare':
        return 'assets/images/co/co_diem_danh_ho.png';
      default:
        return 'assets/images/co/co_tan_sinh_vien.png';
    }
  }

  factory CoType.fromJson(Map<String, dynamic> json) {
    final rarityVal = json['rarity'] as String? ?? 'common';
    int defaultCp = 180;
    int defaultExp = 10;
    double defaultFlee = 0.1;
    double defaultCatchRate = 0.70;
    double defaultSpeed = 2.0;
    List<String> defaultAttrs = ['🌿 Hệ Cỏ', '🏃 Nhanh nhẹn'];

    if (rarityVal == 'boss') {
      defaultCp = 850;
      defaultExp = 200;
      defaultFlee = 0.45;
      defaultCatchRate = 0.20;
      defaultSpeed = 6.0;
      defaultAttrs = ['🔥 Hệ Lửa', '⚡ Bão táp', '👑 Trùm cuối'];
    } else if (rarityVal == 'very_rare') {
      defaultCp = 432;
      defaultExp = 60;
      defaultFlee = 0.30;
      defaultCatchRate = 0.38;
      defaultSpeed = 4.2;
      defaultAttrs = ['🔥 Hệ Lửa', '⚡ Tốc độ cao', '🎓 Thông minh'];
    } else if (rarityVal == 'rare') {
      defaultCp = 310;
      defaultExp = 25;
      defaultFlee = 0.20;
      defaultCatchRate = 0.55;
      defaultSpeed = 3.0;
      defaultAttrs = ['💧 Hệ Nước', '🎭 Lén lút', '📱 Quẹt thẻ thần tốc'];
    }

    return CoType(
      id: json['id'] as String,
      name: json['name'] as String,
      titleVi: json['title_vi'] as String? ?? '',
      description: json['description'] as String? ?? '',
      rarity: rarityVal,
      baseCatchRate: (json['base_catch_rate'] as num?)?.toDouble() ?? defaultCatchRate,
      moveSpeed: (json['move_speed'] as num?)?.toDouble() ?? defaultSpeed,
      fleeRate: (json['flee_rate'] as num?)?.toDouble() ?? defaultFlee,
      exp: (json['exp'] as num?)?.toInt() ?? defaultExp,
      spriteSvg: json['sprite_svg'] as String?,
      cp: (json['cp'] as num?)?.toInt() ?? defaultCp,
      attributes: (json['attributes'] is List)
          ? (json['attributes'] as List).map((e) => e.toString()).toList()
          : defaultAttrs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'title_vi': titleVi,
      'description': description,
      'rarity': rarity,
      'base_catch_rate': baseCatchRate,
      'move_speed': moveSpeed,
      'flee_rate': fleeRate,
      'exp': exp,
      'sprite_svg': spriteSvg,
      'cp': cp,
      'attributes': attributes,
    };
  }

  /// Danh mục 12 loài Cò chính trong Bộ sưu tập DTU
  static List<CoType> allPokedex() {
    return const [
      CoType(
        id: 'co_tan_sinh_vien',
        name: 'Cò Tân Sinh Viên',
        titleVi: 'Chuyên viên mồi chài khóa mới',
        description: 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn". Hay ngơ ngác dừng lại xem bản đồ trường — rất thân thiện và dễ bắt.',
        rarity: 'common',
        baseCatchRate: 0.85,
        moveSpeed: 1.0,
        cp: 145,
        attributes: ['🌿 Hệ Cỏ', '🎒 Balo to', '🗺 Thích đi lạc'],
      ),
      CoType(
        id: 'co_trang',
        name: 'Cò Trắng',
        titleVi: 'Sứ giả hòa bình giảng đường',
        description: 'Loài Cò thuần khiết thường đậu tại các bồn hoa và lối đi bộ giữa khối nhà A và B trường Duy Tân. Đại diện cho tinh thần hiếu học.',
        rarity: 'common',
        baseCatchRate: 0.80,
        moveSpeed: 1.2,
        cp: 190,
        attributes: ['💨 Hệ Gió', '🕊 Thuần khiết', '📚 Yêu sách'],
      ),
      CoType(
        id: 'co_xanh',
        name: 'Cò Xanh',
        titleVi: 'Thợ săn giải nhiệt căn-tin',
        description: 'Hay lượn lờ quanh khu vực căn-tin và các quán trà sữa ven cổng trường. Luôn mang theo năng lượng tươi mát tích cực.',
        rarity: 'common',
        baseCatchRate: 0.75,
        moveSpeed: 1.3,
        cp: 210,
        attributes: ['💧 Hệ Nước', '🧋 Mê trà sữa', '🌿 Thanh mát'],
      ),
      CoType(
        id: 'co_diem_danh_ho',
        name: 'Cò Điểm Danh Hộ',
        titleVi: 'Sát thủ quẹt thẻ MyDTU',
        description: 'Trùm hoodie đen, khẩu trang kín mít, trên tay cả chùm thẻ sinh viên. Lén lút men theo mép giảng đường, nhắm lâu là tẩu thoát ngay.',
        rarity: 'rare',
        baseCatchRate: 0.60,
        moveSpeed: 1.8,
        fleeRate: 0.20,
        exp: 25,
        cp: 320,
        attributes: ['🎭 Lén lút', '⚡ Quẹt thẻ nhanh', '🏃 Tẩu thoát'],
      ),
      CoType(
        id: 'co_vang',
        name: 'Cò Vàng',
        titleVi: 'Thần tài may mắn mùa thi',
        description: 'Tương truyền ai bắt được chú Cò ánh kim này trước giờ thi sẽ gặp toàn đề ôn trúng tủ, điểm số rực rỡ.',
        rarity: 'rare',
        baseCatchRate: 0.55,
        moveSpeed: 2.0,
        fleeRate: 0.20,
        exp: 25,
        cp: 365,
        attributes: ['⚡ Hệ Sấm', '✨ May mắn', '🎯 Ôn trúng tủ'],
      ),
      CoType(
        id: 'co_tim',
        name: 'Cò Tím',
        titleVi: 'Phù thủy đồ án tốt nghiệp',
        description: 'Thường thức trắng đêm tại phòng lab IT hoặc xưởng kiến trúc. Sở hữu tư duy ma thuật có thể fix bug trong 1 nốt nhạc.',
        rarity: 'rare',
        baseCatchRate: 0.50,
        moveSpeed: 2.2,
        fleeRate: 0.20,
        exp: 25,
        cp: 390,
        attributes: ['🔮 Hệ Tâm linh', '💻 Trùm Code', '☕ Nghiện cà phê'],
      ),
      CoType(
        id: 'co_chay_diem',
        name: 'Cò Chạy Điểm',
        titleVi: 'Thánh nâng điểm "uy tín 100%"',
        description: 'Vest xám bảnh bao, kẹp hồ sơ mật, chân đi dép tổ ong huyền thoại. Lướt giật cục, đổi hướng liên tục — ném lưới phải đón đầu.',
        rarity: 'very_rare',
        baseCatchRate: 0.35,
        moveSpeed: 2.8,
        fleeRate: 0.30,
        exp: 60,
        cp: 480,
        attributes: ['💼 Vest xám', '🩴 Dép tổ ong', '⚡ Biến hóa'],
      ),
      CoType(
        id: 'co_do',
        name: 'Cò Đỏ',
        titleVi: 'Ngọn lửa nhiệt huyết DTU',
        description: 'Là biểu tượng của sự nhiệt huyết và không ngừng vươn lên của sinh viên DTU. Thường xuất hiện ở khu vực thư viện và các tòa nhà học thuật.',
        rarity: 'very_rare',
        baseCatchRate: 0.30,
        moveSpeed: 3.0,
        fleeRate: 0.30,
        exp: 60,
        cp: 520,
        attributes: ['🔥 Hệ Lửa', '⚡ Tốc độ cao', '🎓 Thông minh'],
      ),
      CoType(
        id: 'co_bac',
        name: 'Cò Bạc',
        titleVi: 'Học bá học bổng toàn phần',
        description: 'Tỏa ra vầng hào quang bạc lấp lánh của GPA 4.0. Cực kỳ hiếm khi xuất hiện, bay lượn trên đỉnh tháp tòa nhà hiệu bộ.',
        rarity: 'very_rare',
        baseCatchRate: 0.25,
        moveSpeed: 3.2,
        fleeRate: 0.30,
        exp: 60,
        cp: 590,
        attributes: ['🛡 Hệ Kim', '🌟 GPA 4.0', '🏆 Học bổng khủng'],
      ),
      CoType(
        id: 'co_thi_ho',
        name: 'Cò Thi Hộ',
        titleVi: 'Trùm cuối "QUYẾT THI"',
        description: 'Áo cử nhân danh dự, Casio 580FX, bút chì 2B khổng lồ. Giáp giấy thi chặn cú ném thường, rải công thức toán lý làm hoa mắt đối thủ.',
        rarity: 'boss',
        baseCatchRate: 0.15,
        moveSpeed: 4.0,
        fleeRate: 0.45,
        exp: 200,
        cp: 880,
        attributes: ['👑 Trùm Boss', '📐 Casio 580', '🛡 Giáp đề thi'],
      ),
    ];
  }
}
