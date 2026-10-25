import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/repositories/catch_repository.dart';
import '../../../data/services/location_service.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/spawn_provider.dart';

class CatchScreen extends ConsumerStatefulWidget {
  final ActiveSpawn spawn;

  const CatchScreen({super.key, required this.spawn});

  @override
  ConsumerState<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends ConsumerState<CatchScreen>
    with TickerProviderStateMixin {
  late AnimationController _gameLoopController;
  final CatchRepository _catchRepository = CatchRepository();

  // Arena & Cò Physics
  Offset _coPos = const Offset(150, 120);
  Offset _coVelocity = const Offset(2.0, 1.5);
  final double _coRadius = 32.0;

  // Anti-fraud Net (Lưới Chống Gian Lận)
  Offset _launcherPos = const Offset(0, 0);
  Offset? _dragPos;
  Offset? _netPos;
  Offset? _netVelocity;
  final double _netRadius = 36.0;
  bool _isNetFlying = false;
  bool _isProcessingCatch = false;
  bool _hasResult = false;

  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    // Setup 60fps physics loop
    _gameLoopController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_updatePhysics);

    _gameLoopController.repeat();
  }

  @override
  void dispose() {
    _gameLoopController.dispose();
    super.dispose();
  }

  void _updatePhysics() {
    if (!mounted || _isProcessingCatch || _hasResult) return;

    final media = MediaQuery.of(context);
    final arenaWidth = media.size.width;
    final arenaHeight = media.size.height * 0.55;

    // 1. Move target Cò governed by move_speed
    final speedMultiplier = widget.spawn.coType?.moveSpeed ?? 1.0;
    double nextX = _coPos.dx + (_coVelocity.dx * speedMultiplier * 1.5);
    double nextY = _coPos.dy + (_coVelocity.dy * speedMultiplier * 1.5);

    double vx = _coVelocity.dx;
    double vy = _coVelocity.dy;

    // Arena wall collisions
    const topMargin = 70.0;
    if (nextX - _coRadius < 16) {
      nextX = 16 + _coRadius;
      vx = -vx + (_random.nextDouble() * 0.4 - 0.2);
    } else if (nextX + _coRadius > arenaWidth - 16) {
      nextX = arenaWidth - 16 - _coRadius;
      vx = -vx + (_random.nextDouble() * 0.4 - 0.2);
    }

    if (nextY - _coRadius < topMargin) {
      nextY = topMargin + _coRadius;
      vy = -vy + (_random.nextDouble() * 0.4 - 0.2);
    } else if (nextY + _coRadius > arenaHeight) {
      nextY = arenaHeight - _coRadius;
      vy = -vy + (_random.nextDouble() * 0.4 - 0.2);
    }

    // Erratic dash for high speed Cò
    if (speedMultiplier >= 2.5 && _random.nextDouble() < 0.04) {
      vx = (_random.nextDouble() * 4 - 2);
      vy = (_random.nextDouble() * 4 - 2);
    }

    // 2. Net flying physics
    if (_isNetFlying && _netPos != null && _netVelocity != null) {
      final newNetPos = Offset(
        _netPos!.dx + _netVelocity!.dx,
        _netPos!.dy + _netVelocity!.dy,
      );

      // Check collision between Net and Cò

      // 1. Tạo hộp bao chữ nhật (Bounding Box) cho Cò quanh tâm _coPos
      final coAabb = Rect.fromCenter(
        center: _coPos,
        width: _coRadius * 2,
        height: _coRadius * 2,
      );

      // 2. Tạo hộp bao chữ nhật (Bounding Box) cho Lưới ném quanh tâm newNetPos
      final netAabb = Rect.fromCenter(
        center: newNetPos,
        width: _netRadius * 2 * 0.85, // Dung sai 85% để tạo cảm giác ném trúng chân thực
        height: _netRadius * 2 * 0.85,
      );

      // 3. Kiểm tra va chạm theo thuật toán AABB (Axis-Aligned Bounding Box)
      if (coAabb.overlaps(netAabb)) {
        _onNetHit();
        return;
      }
      // ===========================================================================

      // Check out of bounds
      if (newNetPos.dy < topMargin - 20 ||
          newNetPos.dx < 0 ||
          newNetPos.dx > arenaWidth) {
        _resetNet();
      } else {
        _netPos = newNetPos;
      }
    }

    setState(() {
      _coPos = Offset(nextX, nextY);
      _coVelocity = Offset(vx, vy);
    });
  }

  void _onNetHit() {
    _isNetFlying = false;
    _isProcessingCatch = true;
    _triggerCatchRpc();
  }

  void _resetNet() {
    setState(() {
      _isNetFlying = false;
      _netPos = null;
      _netVelocity = null;
    });
  }

 Future<void> _triggerCatchRpc() async {
    final locationService = LocationService();

    try {
      final location = ref.read(locationProvider);

      // 1. Kiểm tra cờ Mock Location từ Geolocator (Nhiệm vụ 1)
      bool isMockedGps = location.isMockLocation;

      // 2. Kiểm tra app Fake GPS đã cài trên máy (Nhiệm vụ 2)
      bool hasFakeGpsApp = await locationService.isFakeGpsInstalled();

      // 3. Kiểm tra Chế độ nhà phát triển (Developer Options) (Nhiệm vụ 3)
      bool isDevMode = await locationService.isDevModeEnabled();

      // Chặn nếu dính bất kỳ vi phạm Anti-cheat nào
      if (isMockedGps || hasFakeGpsApp || isDevMode) {
        String subMessage = 'Hệ thống chống gian lận từ chối ghi nhận thao tác:';
        if (isDevMode) subMessage += '\n• Chế độ nhà phát triển (Developer Options) đang BẬT';
        if (hasFakeGpsApp) subMessage += '\n• Phát hiện ứng dụng Fake GPS/Joystick';
        if (isMockedGps) subMessage += '\n• Tọa độ hiện tại bị giả lập';

        _showFeedbackDialog(
          success: false,
          fled: true,
          title: 'Phát hiện Giả Lập GPS!',
          message: subMessage,
        );
        return;
      }

      if (location.isOutOfCampus) {
        _showFeedbackDialog(
          success: false,
          fled: true,
          title: 'Ngoài Khuôn Viên Trường!',
          message: 'Bạn phải ở trong phạm vi 250m tại 120 Hoàng Minh Thảo.',
        );
        return;
      }

      final result = await _catchRepository.catchCo(
        spawn: widget.spawn,
        userLat: location.currentPosition.latitude,
        userLng: location.currentPosition.longitude,
      );

      if (!mounted) return;

      if (result.success) {
        ref.read(authProvider.notifier).incrementCatchCount();
        ref.read(spawnProvider.notifier).removeCaughtSpawn(widget.spawn.id);

        _showFeedbackDialog(
          success: true,
          fled: false,
          title: 'BẮT THÀNH CÔNG!',
          message: result.message,
        );
      } else {
        _showFeedbackDialog(
          success: false,
          fled: result.fled,
          title: result.fled ? 'CÒ TẨU THOÁT!' : 'THẤT BẠI',
          message: result.message,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showFeedbackDialog(
        success: false,
        fled: false,
        title: 'LỖI HỆ THỐNG',
        message: 'Không thể xử lý yêu cầu: $e',
      );
    } finally {
      // Đảm bảo luôn giải phóng trạng thái chờ, tránh đơ/treo màn hình
      if (mounted) {
        setState(() {
          _hasResult = true;
          _isProcessingCatch = false;
        });
      }
    }
  }

  void _showFeedbackDialog({
    required bool success,
    required bool fled,
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: GameColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(
                success
                    ? Icons.check_circle_rounded
                    : (fled ? Icons.directions_run_rounded : Icons.cancel_rounded),
                color: success ? GameColors.successGreen : GameColors.warningRed,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 12),
              if (success) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GameColors.successGreen.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: GameColors.successGreen.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.military_tech_rounded,
                          color: GameColors.dtuSecondary, size: 22),
                      SizedBox(width: 8),
                      Text(
                        '+1 Điểm thành tích bắt Cò DTU',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop(); // close dialog
                Navigator.of(context).pop(); // back to map
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    success ? GameColors.dtuPrimary : Colors.grey.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Quay Về Bản Đồ'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final coType = widget.spawn.coType;
    final rarityColor = GameColors.getRarityColor(coType?.rarity);
    final size = MediaQuery.of(context).size;
    _launcherPos = Offset(size.width / 2, size.height * 0.78);

    // Tính tỷ lệ bắt gốc theo % (Nhiệm vụ 3)
//    final baseCatchRatePercent =
//        (((coType?.baseCatchRate ?? 0.5) * 100).toInt());

    return Scaffold(
      backgroundColor: GameColors.background,
      appBar: AppBar(
        backgroundColor: GameColors.surface,
        elevation: 0,
        // 1. Nút Rút lui / Quay lại góc trái
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'Rút lui',
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        // 2. Tiêu đề Cò đặt gọn gàng bên trái
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              coType?.name ?? 'Mục Tiêu Cò',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
            Text(
              coType?.titleVi ?? '',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
            ),
          ],
        ),
        centerTitle: false, // Giữ tiêu đề nằm bên trái cạnh nút Back
        actions: [
          // 3. Huy hiệu Độ hiếm góc phải
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: rarityColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: rarityColor, width: 1.5),
            ),
            child: Center(
              child: Text(
                GameColors.getRarityLabel(coType?.rarity),
                style: TextStyle(
                  color: rarityColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. 2D Interactive Canvas Arena
          CustomPaint(
            size: Size(size.width, size.height),
            painter: _ArenaPainter(
              coPos: _coPos,
              coRadius: _coRadius,
              coColor: rarityColor,
              launcherPos: _launcherPos,
              dragPos: _dragPos,
              netPos: _netPos,
              netRadius: _netRadius,
              isNetFlying: _isNetFlying,
              isProcessingCatch: _isProcessingCatch,
            ),
          ),

          // ================= NHIỆM VỤ 3: HIỂN THỊ THÔNG TIN CÒ =================
          // 2. HUD Info Banner (Top) hiển thị Tốc độ, Tỉ lệ bắt gốc, Vũ khí
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: GameColors.surface.withOpacity(0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _hudItem(
                    Icons.speed_rounded,
                    'Tốc độ',
                    '${(coType?.moveSpeed ?? 1.0).toStringAsFixed(1)}x',
                    Colors.orangeAccent,
                  ),
                  _hudItem(
                    Icons.radar_rounded,
                    'Tỉ lệ bắt',
                    '${(((coType?.baseCatchRate ?? 0.5) * 100).toInt())}%',
                    GameColors.dtuAccent,
                  ),
                  _hudItem(
                    Icons.shield_outlined,
                    'Vũ khí',
                    'Lưới Chống G.Lận',
                    GameColors.dtuSecondary,
                  ),
                ],
              ),
            ),
          ),
          // ====================================================================

          // 3. Bottom Gesture Control for Anti-fraud Net
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Column(
              children: [
                if (!_isNetFlying && !_isProcessingCatch)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Kéo lùi để nhắm & Thả tay để BẮN LƯỚI!',
                      style: TextStyle(
                        color: GameColors.dtuSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                // Touch & Flick Pad
                GestureDetector(
                  onPanStart: (details) {
                    if (_isNetFlying || _isProcessingCatch) return;
                    setState(() {
                      _dragPos = details.localPosition;
                    });
                  },
                  onPanUpdate: (details) {
                    if (_isNetFlying || _isProcessingCatch) return;
                    setState(() {
                      _dragPos = details.localPosition;
                    });
                  },
                  onPanEnd: (details) {
                    if (_isNetFlying || _isProcessingCatch || _dragPos == null) {
                      return;
                    }

                    // Compute flick direction & velocity
                    final dragDelta = _dragPos! - const Offset(50, 50);
                    // Invert drag vector for slingshot flick feel, or forward swipe
                    double flickVx = -dragDelta.dx * 0.22;
                    double flickVy = -dragDelta.dy * 0.25;

                    // Clamp minimum forward launch speed
                    if (flickVy > -6.0) flickVy = -12.0;

                    setState(() {
                      _isNetFlying = true;
                      _netPos = _launcherPos;
                      _netVelocity = Offset(flickVx.clamp(-8.0, 8.0), flickVy);
                      _dragPos = null;
                    });
                  },
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          GameColors.dtuSecondary.withOpacity(0.4),
                          GameColors.dtuPrimary.withOpacity(0.8),
                        ],
                      ),
                      border: Border.all(
                        color: GameColors.dtuSecondary,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: GameColors.dtuSecondary.withOpacity(0.5),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.filter_tilt_shift_rounded,
                        color: Colors.white,
                        size: 44,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 4. Processing overlay
          if (_isProcessingCatch)
            Container(
              color: Colors.black45,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    CircularProgressIndicator(
                      color: GameColors.dtuSecondary,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Đang giăng lưới & đối chiếu PostGIS...',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hudItem(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 9, color: Colors.grey),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Custom 2D Canvas Painter for rendering Cò sprite, bounded arena, and the Anti-fraud Net
class _ArenaPainter extends CustomPainter {
  final Offset coPos;
  final double coRadius;
  final Color coColor;
  final Offset launcherPos;
  final Offset? dragPos;
  final Offset? netPos;
  final double netRadius;
  final bool isNetFlying;
  final bool isProcessingCatch;

  _ArenaPainter({
    required this.coPos,
    required this.coRadius,
    required this.coColor,
    required this.launcherPos,
    this.dragPos,
    this.netPos,
    required this.netRadius,
    required this.isNetFlying,
    required this.isProcessingCatch,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1.0;

    // 1. Cyber Grid Background
    const gridSize = 40.0;
    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Render Target Cò
    _drawTargetCo(canvas);

    // 3. Render Aim Trajectory if dragging
    if (dragPos != null) {
      _drawAimTrajectory(canvas);
    }

    // 4. Render Flying or Trapped Net
    if (netPos != null) {
      _drawNet(canvas, netPos!);
    }
  }

  void _drawTargetCo(Canvas canvas) {
    // Glow effect
    final glowPaint = Paint()
      ..color = coColor.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(coPos, coRadius + 6, glowPaint);

    // Body
    final bodyPaint = Paint()..color = coColor;
    canvas.drawCircle(coPos, coRadius, bodyPaint);

    // Inner details (Cò eyes & sunglasses)
    final darkPaint = Paint()..color = Colors.black87;
    // Glasses band
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: coPos, width: coRadius * 1.3, height: 12),
        const Radius.circular(6),
      ),
      darkPaint,
    );

    // White outline
    final outlinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(coPos, coRadius, outlinePaint);
  }

  void _drawAimTrajectory(Canvas canvas) {
    final aimPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.8)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final dragDelta = dragPos! - const Offset(50, 50);
    final targetAim = launcherPos - Offset(dragDelta.dx * 3.0, dragDelta.dy * 3.5);

    canvas.drawLine(launcherPos, targetAim, aimPaint);
    canvas.drawCircle(targetAim, 8, aimPaint..style = PaintingStyle.fill);
  }

  void _drawNet(Canvas canvas, Offset pos) {
    final netPaint = Paint()
      ..color = GameColors.dtuSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final fillPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.25)
      ..style = PaintingStyle.fill;

    // Outer ring
    canvas.drawCircle(pos, netRadius, fillPaint);
    canvas.drawCircle(pos, netRadius, netPaint);

    // Mesh Grid Pattern
    final meshPaint = Paint()
      ..color = Colors.white.withOpacity(0.6)
      ..strokeWidth = 1.0;

    for (double i = -netRadius + 8; i < netRadius; i += 12) {
      canvas.drawLine(
        Offset(pos.dx + i, pos.dy - math.sqrt(netRadius * netRadius - i * i)),
        Offset(pos.dx + i, pos.dy + math.sqrt(netRadius * netRadius - i * i)),
        meshPaint,
      );
      canvas.drawLine(
        Offset(pos.dx - math.sqrt(netRadius * netRadius - i * i), pos.dy + i),
        Offset(pos.dx + math.sqrt(netRadius * netRadius - i * i), pos.dy + i),
        meshPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaPainter oldDelegate) => true;
}
