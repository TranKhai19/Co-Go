import 'package:flutter/material.dart';

import '../../../../core/constants/game_colors.dart';

/// 2D Classroom / Lecture Hall Background for DTU (Giảng đường Đại học Duy Tân)
///
/// Designed with high performance (RepaintBoundary & shouldRepaint=false)
/// to maintain a smooth 60fps during projectile and physics animations.
class ClassroomBackground2D extends StatelessWidget {
  const ClassroomBackground2D({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(
        painter: _ClassroomPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _ClassroomPainter extends CustomPainter {
  const _ClassroomPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Proportional layout guide
    final wallBottomY = h * 0.58;
    final platformHeight = h * 0.08;
    final floorStartY = wallBottomY + platformHeight;

    _drawCeilingAndWall(canvas, w, wallBottomY);
    _drawCeilingLamps(canvas, w);
    _drawWallClock(canvas, w * 0.86, 38.0);
    _drawWallSpeaker(canvas, w * 0.12, 38.0);
    _drawChalkboard(canvas, w, h, wallBottomY);
    _drawLecturerPlatform(canvas, w, wallBottomY, floorStartY);
    _drawClassroomFloor(canvas, w, floorStartY, h);
    _drawForegroundDesks(canvas, w, h);
  }

  /// 1. Tường giảng đường và ánh sáng dịu
  void _drawCeilingAndWall(Canvas canvas, double w, double wallBottomY) {
    final wallRect = Rect.fromLTWH(0, 0, w, wallBottomY);
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF1E2330), // Deep blue-gray ceiling tint
          Color(0xFF282F3D), // Modern classroom wall
          Color(0xFF212631),
        ],
      ).createShader(wallRect);
    canvas.drawRect(wallRect, wallPaint);

    // Subtle wall paneling / wainscoting line
    final trimPaint = Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..strokeWidth = 2.0;
    canvas.drawLine(Offset(0, wallBottomY - 14), Offset(w, wallBottomY - 14), trimPaint);
  }

  /// 2. Đèn huỳnh quang trần giảng đường (Hanging Fluorescent Lights with Soft Glow)
  void _drawCeilingLamps(Canvas canvas, double w) {
    final lampXs = [w * 0.28, w * 0.72];
    for (final lx in lampXs) {
      // Wire
      final wirePaint = Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(lx, 0), Offset(lx, 16), wirePaint);

      // Lamp casing
      final lampRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(lx, 18), width: 70, height: 5),
        const Radius.circular(2),
      );
      canvas.drawRRect(lampRect, Paint()..color = const Color(0xFFD8DCE5));

      // Light glow down onto the board
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(0.12),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(lx, 20), radius: 80));
      canvas.drawCircle(Offset(lx, 20), 80, glowPaint);
    }
  }

  /// 3. Đồng hồ treo tường giảng đường (Classroom Wall Clock at 09:30 AM)
  void _drawWallClock(Canvas canvas, double cx, double cy) {
    const radius = 17.0;

    // Outer bezel (DTU Red trim)
    final bezelPaint = Paint()
      ..color = GameColors.dtuPrimary
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), radius, bezelPaint);

    // Inner white face
    final facePaint = Paint()..color = const Color(0xFFF8F9FA);
    canvas.drawCircle(Offset(cx, cy), radius - 2.5, facePaint);

    // Hour notches (12, 3, 6, 9)
    final notchPaint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(cx, cy - radius + 4), Offset(cx, cy - radius + 7), notchPaint);
    canvas.drawLine(Offset(cx, cy + radius - 7), Offset(cx, cy + radius - 4), notchPaint);
    canvas.drawLine(Offset(cx - radius + 4, cy), Offset(cx - radius + 7, cy), notchPaint);
    canvas.drawLine(Offset(cx + radius - 7, cy), Offset(cx + radius - 4, cy), notchPaint);

    // Clock Hands (Hour pointing to ~9, Minute pointing to 6 -> 9:30 AM)
    final handPaint = Paint()
      ..color = const Color(0xFF1E222D)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    // Hour hand
    canvas.drawLine(Offset(cx, cy), Offset(cx - 7, cy - 1), handPaint);
    // Minute hand
    canvas.drawLine(Offset(cx, cy), Offset(cx, cy + 9), handPaint..strokeWidth = 1.2);

    // Center pin
    canvas.drawCircle(Offset(cx, cy), 1.5, Paint()..color = GameColors.dtuPrimary);
  }

  /// 4. Loa thông báo lớp học (Wall Speaker)
  void _drawWallSpeaker(Canvas canvas, double cx, double cy) {
    final speakerRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: 22, height: 26),
      const Radius.circular(3),
    );
    canvas.drawRRect(speakerRect, Paint()..color = const Color(0xFF374151));

    // Grille lines
    final linePaint = Paint()
      ..color = Colors.black45
      ..strokeWidth = 1.2;
    for (double dy = -7; dy <= 7; dy += 3.5) {
      canvas.drawLine(Offset(cx - 7, cy + dy), Offset(cx + 7, cy + dy), linePaint);
    }
  }

  /// 5. Bảng xanh giảng đường DTU (Large Green Chalkboard with chalk writings)
  void _drawChalkboard(Canvas canvas, double w, double h, double wallBottomY) {
    final boardMargin = w * 0.05;
    final boardTop = 50.0;
    final boardBottom = wallBottomY - 26.0;
    final boardWidth = w - (boardMargin * 2);
    final boardHeight = boardBottom - boardTop;

    final outerFrameRect = Rect.fromLTWH(boardMargin, boardTop, boardWidth, boardHeight);

    // A. Outer Wooden/Aluminum Frame
    final framePaint = Paint()
      ..color = const Color(0xFF6D4C41) // Warm walnut wood
      ..style = PaintingStyle.fill;
    final outerRRect = RRect.fromRectAndRadius(outerFrameRect, const Radius.circular(8));
    canvas.drawRRect(outerRRect, framePaint);

    // Frame shadow
    final shadowPaint = Paint()
      ..color = Colors.black45
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawRRect(outerRRect.shift(const Offset(0, 4)), shadowPaint);

    // B. Inner Green Board Surface
    const borderThickness = 6.0;
    final innerBoardRect = Rect.fromLTWH(
      boardMargin + borderThickness,
      boardTop + borderThickness,
      boardWidth - (borderThickness * 2),
      boardHeight - (borderThickness * 2),
    );
    final innerBoardRRect = RRect.fromRectAndRadius(innerBoardRect, const Radius.circular(4));

    final boardPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF143B2A), // Classic deep classroom chalkboard green
          Color(0xFF1B4D37),
          Color(0xFF123425),
        ],
      ).createShader(innerBoardRect);
    canvas.drawRRect(innerBoardRRect, boardPaint);

    // Subtle chalk dust haze on board
    final dustPaint = Paint()
      ..color = Colors.white.withOpacity(0.025)
      ..style = PaintingStyle.fill;
    canvas.drawRect(innerBoardRect, dustPaint);

    // C. Chalk Tray (Máng để phấn và giẻ lau)
    final trayRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(boardMargin - 2, boardBottom - 2, boardWidth + 4, 8),
      const Radius.circular(2),
    );
    canvas.drawRRect(trayRect, Paint()..color = const Color(0xFF90A4AE));

    // Eraser (Giẻ lau bảng) on the right of the tray
    final eraserRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(boardMargin + boardWidth - 55, boardBottom - 6, 26, 7),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(eraserRect, Paint()..color = const Color(0xFF455A64));
    // Felt sponge bottom
    canvas.drawRect(
      Rect.fromLTWH(boardMargin + boardWidth - 55, boardBottom - 2, 26, 3),
      Paint()..color = const Color(0xFFECEFF1),
    );

    // Chalk sticks (Viên phấn trắng, vàng, đỏ)
    final chalkPaint = Paint()..strokeCap = StrokeCap.round;
    // White chalk
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(boardMargin + 30, boardBottom - 5, 14, 4),
        const Radius.circular(1),
      ),
      chalkPaint..color = Colors.white,
    );
    // Yellow chalk
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(boardMargin + 48, boardBottom - 5, 12, 4),
        const Radius.circular(1),
      ),
      chalkPaint..color = const Color(0xFFFFEB3B),
    );
    // DTU Red chalk
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(boardMargin + 64, boardBottom - 5, 10, 4),
        const Radius.circular(1),
      ),
      chalkPaint..color = const Color(0xFFFF5252),
    );

    // D. Chalk text & fun student math graffiti on the chalkboard
    _drawChalkboardWritings(canvas, innerBoardRect);
  }

  /// Vẽ chữ phấn & các công thức vui nhộn của sinh viên DTU lên bảng
  void _drawChalkboardWritings(Canvas canvas, Rect boardRect) {
    // 1. Header: ĐẠI HỌC DUY TÂN • GIẢNG ĐƯỜNG 2D
    final titlePainter = TextPainter(
      text: const TextSpan(
        text: 'ĐẠI HỌC DUY TÂN  •  GIẢNG ĐƯỜNG 2D',
        style: TextStyle(
          color: Color(0xD9FFFFFF),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final titleX = boardRect.center.dx - (titlePainter.width / 2);
    titlePainter.paint(canvas, Offset(titleX, boardRect.top + 8));

    // Chalk Underline
    final linePaint = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(titleX - 10, boardRect.top + 24),
      Offset(titleX + titlePainter.width + 10, boardRect.top + 24),
      linePaint,
    );

    // 2. Left column notes (Toán cao cấp & Deadline)
    final leftNotes = TextPainter(
      text: const TextSpan(
        children: [
          TextSpan(
            text: 'Môn: Kỹ Năng Bắt Cò\n',
            style: TextStyle(
              color: Color(0xCCFFEB3B),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              height: 1.5,
            ),
          ),
          TextSpan(
            text: '• Đậu bục giảng: Dễ tóm\n'
                '• Bay lượn: Ném đón đầu!\n'
                '• Deadline nộp: 23:59 ⚠️\n',
            style: TextStyle(
              color: Color(0xB3FFFFFF),
              fontSize: 9,
              height: 1.4,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: boardRect.width * 0.45);

    leftNotes.paint(canvas, Offset(boardRect.left + 12, boardRect.top + 34));

    // 3. Right column: Math & Physics formulas (Chữ phấn hài hước)
    final rightNotes = TextPainter(
      text: const TextSpan(
        children: [
          TextSpan(
            text: '∫ Qua_Môn(t) dt = 10đ\n',
            style: TextStyle(
              color: Color(0xCC80D8FF),
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          TextSpan(
            text: 'lim (Cò → Net) = SUCCESS!\n',
            style: TextStyle(
              color: Color(0xCCB9F6CA),
              fontSize: 9,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
          TextSpan(
            text: 'Casio 580 | MyDTU pass',
            style: TextStyle(
              color: Color(0x99FFFFFF),
              fontSize: 8.5,
              fontStyle: FontStyle.italic,
              height: 1.4,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: boardRect.width * 0.48);

    rightNotes.paint(canvas, Offset(boardRect.right - rightNotes.width - 12, boardRect.top + 34));

    // 4. Subtle chalk coordinate graph sketch in center bottom
    final chalkGraphPaint = Paint()
      ..color = const Color(0x33FFFFFF)
      ..strokeWidth = 1.0;
    final graphCenterX = boardRect.center.dx;
    final graphCenterY = boardRect.bottom - 24;

    // Mini axes
    canvas.drawLine(
      Offset(graphCenterX - 28, graphCenterY),
      Offset(graphCenterX + 28, graphCenterY),
      chalkGraphPaint,
    );
    canvas.drawLine(
      Offset(graphCenterX, graphCenterY - 18),
      Offset(graphCenterX, graphCenterY + 14),
      chalkGraphPaint,
    );

    // Parabola sketch
    final path = Path();
    for (double x = -24; x <= 24; x += 3) {
      final y = -(x * x) / 36.0;
      if (x == -24) {
        path.moveTo(graphCenterX + x, graphCenterY + y);
      } else {
        path.lineTo(graphCenterX + x, graphCenterY + y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x44FFEB3B)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke,
    );
  }

  /// 6. Bục giảng giáo viên (Lecturer Stage / Wooden Platform)
  void _drawLecturerPlatform(Canvas canvas, double w, double startY, double endY) {
    final platformRect = Rect.fromLTWH(0, startY - 12, w, (endY - startY) + 12);

    // Stage wooden planks
    final stagePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF3E2723), // Dark mahogany / teak wood
          Color(0xFF4E342E),
          Color(0xFF2C1B18),
        ],
      ).createShader(platformRect);
    canvas.drawRect(platformRect, stagePaint);

    // Stage rim / nosing
    final rimPaint = Paint()
      ..color = const Color(0xFFD7CCC8).withOpacity(0.3)
      ..strokeWidth = 2.0;
    canvas.drawLine(Offset(0, endY), Offset(w, endY), rimPaint);

    // Podium (Bục đứng giảng viên) on the left side
    _drawPodium(canvas, w * 0.16, startY + 6);
  }

  /// Bục giảng đứng bằng gỗ (Lecturer Podium with Mic & DTU Books)
  void _drawPodium(Canvas canvas, double px, double py) {
    const podW = 42.0;
    const podH = 50.0;

    // Podium Body
    final podRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(px, py + 12), width: podW, height: podH),
      const Radius.circular(3),
    );
    canvas.drawRRect(podRect, Paint()..color = const Color(0xFF4E342E));

    // Top slanted desk surface
    final topRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(px, py - 14), width: podW + 8, height: 10),
      const Radius.circular(2),
    );
    canvas.drawRRect(topRect, Paint()..color = const Color(0xFF6D4C41));

    // DTU Emblem strip on podium
    final emblemRect = Rect.fromCenter(center: Offset(px, py + 6), width: 18, height: 14);
    canvas.drawRect(emblemRect, Paint()..color = GameColors.dtuPrimary);

    // Gooseneck Microphone
    final micPaint = Paint()
      ..color = const Color(0xFF212121)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final micPath = Path()
      ..moveTo(px + 8, py - 18)
      ..quadraticBezierTo(px + 12, py - 28, px + 5, py - 32);
    canvas.drawPath(micPath, micPaint);
    canvas.drawCircle(Offset(px + 5, py - 32), 2.5, Paint()..color = Colors.black87);

    // Textbook stack on podium ("DTU")
    final bookPaint = Paint()..color = GameColors.dtuAccent;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(px - 8, py - 18), width: 16, height: 5),
        const Radius.circular(1),
      ),
      bookPaint,
    );
  }

  /// 7. Sàn phòng học (Classroom Floor with Perspective Tiles)
  void _drawClassroomFloor(Canvas canvas, double w, double startY, double endY) {
    final floorRect = Rect.fromLTWH(0, startY, w, endY - startY);
    final floorPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF263238), // Neutral ceramic classroom tile tone
          Color(0xFF1E272C),
          Color(0xFF141A1E),
        ],
      ).createShader(floorRect);
    canvas.drawRect(floorRect, floorPaint);

    // Perspective floor lines converging toward center vanishing point
    final tileLinePaint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1.0;

    final vp = Offset(w / 2, startY - 60); // Vanishing point
    final lineCount = 7;
    for (int i = 0; i <= lineCount; i++) {
      final floorBottomX = (w / lineCount) * i;
      canvas.drawLine(vp, Offset(floorBottomX, endY), tileLinePaint);
    }

    // Horizontal tile rows
    final rowHeights = [0.25, 0.55, 0.85];
    for (final factor in rowHeights) {
      final ry = startY + (endY - startY) * factor;
      canvas.drawLine(Offset(0, ry), Offset(w, ry), tileLinePaint);
    }
  }

  /// 8. Bàn học sinh viên ở tiền cảnh (Student Desks in Foreground FPV)
  void _drawForegroundDesks(Canvas canvas, double w, double h) {
    // Left student desk
    final leftDeskPath = Path()
      ..moveTo(0, h * 0.82)
      ..lineTo(w * 0.32, h * 0.88)
      ..lineTo(w * 0.28, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      leftDeskPath,
      Paint()..color = const Color(0xFF3E2723).withOpacity(0.85),
    );

    // Left desk rim
    canvas.drawLine(
      Offset(0, h * 0.82),
      Offset(w * 0.32, h * 0.88),
      Paint()
        ..color = const Color(0xFF8D6E63).withOpacity(0.6)
        ..strokeWidth = 2.5,
    );

    // Student Notebook on left desk
    final notebookRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.12, h * 0.90), width: 34, height: 26),
      const Radius.circular(2),
    );
    canvas.drawRRect(notebookRect, Paint()..color = Colors.white70);
    // Pen
    canvas.drawLine(
      Offset(w * 0.18, h * 0.87),
      Offset(w * 0.19, h * 0.93),
      Paint()
        ..color = GameColors.dtuPrimary
        ..strokeWidth = 2.0,
    );

    // Student Bubble Tea / Coffee Cup
    final cupPaint = Paint()..color = const Color(0xFFFFB74D);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.23, h * 0.92), width: 14, height: 20),
        const Radius.circular(3),
      ),
      cupPaint,
    );
    // Straw
    canvas.drawLine(
      Offset(w * 0.23, h * 0.92 - 10),
      Offset(w * 0.25, h * 0.92 - 16),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.8,
    );

    // Right student desk
    final rightDeskPath = Path()
      ..moveTo(w, h * 0.82)
      ..lineTo(w * 0.68, h * 0.88)
      ..lineTo(w * 0.72, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      rightDeskPath,
      Paint()..color = const Color(0xFF3E2723).withOpacity(0.85),
    );

    // Right desk rim
    canvas.drawLine(
      Offset(w, h * 0.82),
      Offset(w * 0.68, h * 0.88),
      Paint()
        ..color = const Color(0xFF8D6E63).withOpacity(0.6)
        ..strokeWidth = 2.5,
    );

    // Student Calculator (Casio fx-580) on right desk
    final casioRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.84, h * 0.91), width: 22, height: 32),
      const Radius.circular(3),
    );
    canvas.drawRRect(casioRect, Paint()..color = const Color(0xFF263238));
    // Casio screen
    canvas.drawRect(
      Rect.fromCenter(center: Offset(w * 0.84, h * 0.86), width: 16, height: 7),
      Paint()..color = const Color(0xFFCFD8DC),
    );
  }

  @override
  bool shouldRepaint(covariant _ClassroomPainter oldDelegate) => false;
}
