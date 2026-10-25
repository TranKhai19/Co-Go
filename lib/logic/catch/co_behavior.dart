import '../../data/models/co_type.dart';

/// Per-species AI & minigame tuning for the catch encounter.
///
/// Difficulty ladder (easy -> hard):
/// Cò Tân Sinh Viên -> Cò Điểm Danh Hộ -> Cò Chạy Điểm -> Cò Thi Hộ (boss)
class CoBehavior {
  /// Chance per second (while flying) to land and stay still for a moment.
  final double perchChancePerSec;

  /// Perch duration range in seconds.
  final double perchMin;
  final double perchMax;

  /// Chance per second to perform a sudden dash toward a new spot.
  final double dashChancePerSec;

  /// How fast the alertness meter fills while the player is aiming (per second).
  final double alertRate;

  /// Strength of the struggle once netted (meter drain per second).
  final double struggleStrength;

  /// Amount of progress added per player tap during struggle minigame.
  final double playerTapGain;

  /// Starting progress level (0.0 to 1.0) when net first lands.
  final double initialStruggleBase;

  /// Time limit in seconds for the minigame before Cò breaks free.
  final double struggleDuration;

  /// Visual & haptic shake amplitude in pixels.
  final double shakeIntensity;

  /// Human-readable label for resistance level.
  final String resistanceLabel;

  /// Boss mechanic: exam-paper shield deflects "Nice" throws — needs Great or better.
  final bool requiresGreatShot;

  /// Boss mechanic: periodically throws a cloud of math formulas that hides the catch ring.
  final bool throwsFormulaFog;

  /// Hugs the arena edges (sneaky movement).
  final bool hugsEdges;

  final List<String> idleLines;
  final List<String> perchLines;
  final List<String> dodgeLines;
  final List<String> alertLines;
  final List<String> struggleLines;
  final List<String> breakFreeLines;
  final List<String> caughtLines;

  const CoBehavior({
    required this.perchChancePerSec,
    required this.perchMin,
    required this.perchMax,
    required this.dashChancePerSec,
    required this.alertRate,
    required this.struggleStrength,
    required this.playerTapGain,
    required this.initialStruggleBase,
    required this.struggleDuration,
    required this.shakeIntensity,
    required this.resistanceLabel,
    this.requiresGreatShot = false,
    this.throwsFormulaFog = false,
    this.hugsEdges = false,
    required this.idleLines,
    required this.perchLines,
    required this.dodgeLines,
    required this.alertLines,
    required this.struggleLines,
    required this.breakFreeLines,
    required this.caughtLines,
  });

  static CoBehavior of(CoType? type) {
    switch (type?.id) {
      case 'co_tan_sinh_vien':
        return tanSinhVien;
      case 'co_diem_danh_ho':
        return diemDanhHo;
      case 'co_chay_diem':
        return chayDiem;
      case 'co_thi_ho':
        return thiHo;
    }
    switch (type?.rarity) {
      case 'boss':
        return thiHo;
      case 'very_rare':
        return chayDiem;
      case 'rare':
        return diemDanhHo;
      default:
        return tanSinhVien;
    }
  }

  static const tanSinhVien = CoBehavior(
    perchChancePerSec: 0.45,
    perchMin: 2.0,
    perchMax: 3.2,
    dashChancePerSec: 0.0,
    alertRate: 0.08,
    struggleStrength: 0.08,
    playerTapGain: 0.22,
    initialStruggleBase: 0.65,
    struggleDuration: 7.0,
    shakeIntensity: 5.0,
    resistanceLabel: 'Yếu',
    idleLines: [
      'Bao qua môn 10 điểm nè bạn ơi!',
      'Trường to quá, phòng 701 ở đâu vậy?',
      'Tờ rơi miễn phí, cầm đi cầm đi!',
    ],
    perchLines: [
      'Để xem bản đồ trường cái đã...',
      'Ủa, khu A hay khu B ta?',
    ],
    dodgeLines: ['Ơ hú hồn!', 'Suýt nữa thì toang!'],
    alertLines: ['Hình như có ai đang nhìn mình...'],
    struggleLines: ['Thả em ra, em mới năm nhất mà!', 'Ối ối lưới gì mà chắc thế!'],
    breakFreeLines: ['Thoát rồi! Mẹ ơi cứu con!'],
    caughtLines: ['Oái... em chỉ phát tờ rơi hộ thôi mà!'],
  );

  static const diemDanhHo = CoBehavior(
    perchChancePerSec: 0.28,
    perchMin: 1.2,
    perchMax: 2.0,
    dashChancePerSec: 0.08,
    alertRate: 0.12,
    struggleStrength: 0.18,
    playerTapGain: 0.17,
    initialStruggleBase: 0.52,
    struggleDuration: 6.5,
    shakeIntensity: 8.0,
    resistanceLabel: 'Trung Bình',
    hugsEdges: true,
    idleLines: [
      'Quẹt thẻ MyDTU 20k/buổi!',
      'Điểm danh hộ, bao chuyên cần!',
      'Nhìn gì, thẻ ai chả là thẻ!',
    ],
    perchLines: ['Quét QR cái... xong!', 'Lớp này 5 thẻ, lớp kia 7 thẻ...'],
    dodgeLines: ['Lêu lêu, trượt rồi!', 'Hụt rồi nhé cưng!'],
    alertLines: ['Có giám thị! Chuồn thôi!', 'Camera đang quay hả?!'],
    struggleLines: ['Buông ra! Còn 3 lớp chưa quẹt!', 'Đừng chụp mặt tui!'],
    breakFreeLines: ['Hoodie trơn lắm, bắt không nổi đâu!'],
    caughtLines: ['Thôi xong, tịch thu hết thẻ rồi...'],
  );

  static const chayDiem = CoBehavior(
    perchChancePerSec: 0.16,
    perchMin: 0.8,
    perchMax: 1.4,
    dashChancePerSec: 0.35,
    alertRate: 0.18,
    struggleStrength: 0.28,
    playerTapGain: 0.13,
    initialStruggleBase: 0.42,
    struggleDuration: 6.0,
    shakeIntensity: 11.0,
    resistanceLabel: 'Mạnh',
    idleLines: [
      'Uy tín 100%, bảo hành điểm B+!',
      'Chuyển khoản trước, điểm về sau!',
      'Hồ sơ đầy đủ, anh lo hết!',
    ],
    perchLines: ['Để anh kiểm tra cặp hồ sơ...', 'Alo, vâng em nghe...'],
    dodgeLines: ['Chậm tay là anh lặn đấy!', 'Dép tổ ong nhưng chạy nhanh lắm nhé!'],
    alertLines: ['Ơ thanh tra! Anh đi đây!'],
    struggleLines: ['Có gì từ từ nói chuyện em ơi!', 'Anh có quen người trong phòng đào tạo!'],
    breakFreeLines: ['Hẹn gặp lại mùa thi sau nhé!'],
    caughtLines: ['Thôi được rồi... anh hoàn tiền là được chứ gì!'],
  );

  static const thiHo = CoBehavior(
    perchChancePerSec: 0.12,
    perchMin: 0.8,
    perchMax: 1.5,
    dashChancePerSec: 0.45,
    alertRate: 0.22,
    struggleStrength: 0.38,
    playerTapGain: 0.10,
    initialStruggleBase: 0.32,
    struggleDuration: 5.5,
    shakeIntensity: 15.0,
    resistanceLabel: 'Cực Mạnh (Boss)',
    requiresGreatShot: false,
    throwsFormulaFog: true,
    idleLines: [
      'Casio 580 bấm ra đáp án rồi!',
      'Tích phân đạo hàm anh cân hết!',
      'QUYẾT THI! Thi hộ trọn gói!',
    ],
    perchLines: ['Để anh giải nốt câu 5...', 'y + tot = ... à ra rồi!'],
    dodgeLines: ['Lưới bay ghê đấy!', 'Ném thế chưa trúng anh đâu!'],
    alertLines: ['Rải công thức! Hoa mắt chưa?'],
    struggleLines: ['Đề này anh làm 15 phút là xong!', 'Bút chì của anh đâu rồi!!'],
    breakFreeLines: ['Thủ khoa đâu dễ bị bắt!'],
    caughtLines: ['Không... sự nghiệp thi hộ của anh!'],
  );
}
