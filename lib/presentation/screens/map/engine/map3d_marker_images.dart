import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/game_colors.dart';

/// Vẽ sẵn các icon (PNG) để MapLibre hiển thị dưới dạng symbol native.
/// Icon được vẽ ở [pixelRatio] cao để sắc nét trên màn hình Retina.
class Map3DMarkerImages {
  Map3DMarkerImages._();

  static const double pixelRatio = 3.0;
  static final Map<String, ui.Image> _spriteCache = {};

  static Future<ui.Image?> _loadAsset(String asset) async {
    final cached = _spriteCache[asset];
    if (cached != null) return cached;
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: 160,
      );
      final frame = await codec.getNextFrame();
      _spriteCache[asset] = frame.image;
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> _render(
    double w,
    double h,
    void Function(Canvas c) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(pixelRatio);
    paint(canvas);
    final image = await recorder
        .endRecording()
        .toImage((w * pixelRatio).ceil(), (h * pixelRatio).ceil());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Vẽ ảnh sprite vào hình tròn, căn vào phần đầu nhân vật (giống CoMarkerWidget).
  static void _drawSpriteInCircle(Canvas c, ui.Image? img, Offset center, double r) {
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: r)));
    c.drawCircle(center, r, Paint()..color = const Color(0xFFFFFFFF));
    if (img != null) {
      final iw = img.width.toDouble();
      final ih = img.height.toDouble();
      final side = math.min(iw, ih);
      // Alignment(0.1, -0.85) ⇒ lấy vùng vuông gần đỉnh ảnh.
      final left = (iw - side) * 0.55;
      final top = (ih - side) * 0.075;
      c.drawImageRect(
        img,
        Rect.fromLTWH(left, top, side, side),
        Rect.fromCircle(center: center, radius: r),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    c.restore();
  }

  /// Icon Cò dạng "ghim" nổi: vòng tròn ảnh + viền màu độ hiếm + mũi nhọn chạm đất + bóng.
  static Future<Uint8List> coMarker({
    required String spriteAsset,
    required String? rarity,
    required bool isBoss,
    required bool highlighted,
  }) async {
    final img = await _loadAsset(spriteAsset);
    final color = isBoss ? const Color(0xFFF59E0B) : GameColors.getRarityColor(rarity);
    const w = 64.0, h = 78.0;
    final r = isBoss ? 25.0 : 22.0;
    const center = Offset(w / 2, 30);

    return _render(w, h, (c) {
      // Bóng đổ trên mặt đất (elip) tạo cảm giác lơ lửng trong 3D
      c.drawOval(
        Rect.fromCenter(center: const Offset(w / 2, h - 4), width: 26, height: 7),
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      // Mũi ghim
      final tip = Path()
        ..moveTo(w / 2 - 9, center.dy + r - 6)
        ..lineTo(w / 2, h - 7)
        ..lineTo(w / 2 + 9, center.dy + r - 6)
        ..close();
      c.drawPath(tip, Paint()..color = color);
      // Hào quang khi ở gần / Boss / God Mode
      if (highlighted || isBoss) {
        c.drawCircle(
          center,
          r + 6,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      // Viền
      c.drawCircle(center, r + 3, Paint()..color = color);
      _drawSpriteInCircle(c, img, center, r);
      if (isBoss) {
        // Vương miện nhỏ
        final crown = Path()
          ..moveTo(w / 2 - 10, 8)
          ..lineTo(w / 2 - 10, 0)
          ..lineTo(w / 2 - 5, 4)
          ..lineTo(w / 2, -1)
          ..lineTo(w / 2 + 5, 4)
          ..lineTo(w / 2 + 10, 0)
          ..lineTo(w / 2 + 10, 8)
          ..close();
        c.save();
        c.translate(0, 1);
        c.drawPath(crown, Paint()..color = const Color(0xFFFFC94A));
        c.restore();
      }
    });
  }

  /// Avatar người chơi (mascot) – billboard luôn quay về phía camera.
  static Future<Uint8List> userAvatar() async {
    final img = await _loadAsset('assets/images/mascot/co_mascot.png');
    const w = 56.0, h = 56.0;
    const center = Offset(w / 2, h / 2);
    return _render(w, h, (c) {
      c.drawCircle(center, 26, Paint()..color = GameColors.radarPulse.withValues(alpha: 0.28));
      c.drawCircle(
        center.translate(0, 2),
        18,
        Paint()
          ..color = const Color(0x44000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawCircle(center, 18, Paint()..color = const Color(0xFFFFFFFF));
      _drawSpriteInCircle(c, img, center, 15.5);
    });
  }

  /// Nón hướng nhìn (heading cone) nằm phẳng trên mặt đất, xoay theo la bàn.
  static Future<Uint8List> headingCone() async {
    const w = 120.0, h = 120.0;
    const center = Offset(w / 2, h / 2);
    return _render(w, h, (c) {
      final rect = Rect.fromCircle(center: center, radius: 58);
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          center,
          58,
          [
            GameColors.info.withValues(alpha: 0.65),
            GameColors.info.withValues(alpha: 0.0),
          ],
        );
      // Hình quạt 70° hướng lên trên (Bắc của icon)
      c.drawArc(rect, -math.pi / 2 - 0.61, 1.22, true, paint);
    });
  }
}
