import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/game_colors.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/repositories/catch_repository.dart';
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

  // --- BIẾN TRẠNG THÁI GAME ---
  Offset _coPos = const Offset(150, 120);
  Offset _coVelocity = const Offset(2.0, 1.5);
  final double _coRadius = 32.0;
  double _coAngle = 0.0;
  double _flapTime = 0.0;

  Offset _launcherPos = const Offset(0, 0);
  Offset? _panStartPos;
  Offset? _dragPos;
  Offset? _netPos;
  Offset? _netVelocity;
  final double _netRadius = 36.0;
  bool _isNetFlying = false;
  bool _isProcessingCatch = false;
  bool _hasResult = false;

  final double _gravity = 0.35;
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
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
    const topMargin = 70.0;

    // 1. TÍNH TOÁN CÒ
    final speedMultiplier = widget.spawn.coType?.moveSpeed ?? 1.0;
    double nextX = _coPos.dx + (_coVelocity.dx * speedMultiplier * 1.5);
    double nextY = _coPos.dy + (_coVelocity.dy * speedMultiplier * 1.5);

    double vx = _coVelocity.dx;
    double vy = _coVelocity.dy;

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

    if (speedMultiplier >= 2.5 && _random.nextDouble() < 0.04) {
      vx = (_random.nextDouble() * 4 - 2);
      vy = (_random.nextDouble() * 4 - 2);
    }

    double nextAngle = _coAngle;
    if (vx.abs() > 0.1 || vy.abs() > 0.1) {
      nextAngle = math.atan2(vy, vx);
    }

    // 2. TÍNH TOÁN LƯỚI
    Offset? newNetPos = _netPos;
    Offset? updatedNetVelocity = _netVelocity;
    bool netHit = false;
    bool outOfBounds = false;

    if (_isNetFlying && _netPos != null && _netVelocity != null) {
      updatedNetVelocity = Offset(
        _netVelocity!.dx,
        _netVelocity!.dy + _gravity,
      );

      newNetPos = Offset(
        _netPos!.dx + updatedNetVelocity.dx,
        _netPos!.dy + updatedNetVelocity.dy,
      );

      // AABB COLLISION
      final Rect coBox = Rect.fromCircle(
        center: Offset(nextX, nextY),
        radius: _coRadius * 0.8,
      );
      final Rect netBox = Rect.fromCircle(
        center: newNetPos,
        radius: _netRadius * 0.8,
      );

      if (coBox.overlaps(netBox)) {
        netHit = true;
      } else if (newNetPos.dy < topMargin - 100 ||
          newNetPos.dx < -50 ||
          newNetPos.dx > arenaWidth + 50 ||
          newNetPos.dy > media.size.height + 50) {
        outOfBounds = true;
      }
    }

    // 3. CẬP NHẬT UI
    setState(() {
      _coPos = Offset(nextX, nextY);
      _coVelocity = Offset(vx, vy);
      _coAngle = nextAngle;
      _flapTime += 0.15;

      if (outOfBounds) {
        _isNetFlying = false;
        _netPos = null;
        _netVelocity = null;
      } else if (newNetPos != null && updatedNetVelocity != null && !netHit) {
        _netPos = newNetPos;
        _netVelocity = updatedNetVelocity;
      }
    });

    if (netHit) {
      _onNetHit();
    }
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
      _dragPos = null;
      _panStartPos = null;
    });
  }

  Future<void> _triggerCatchRpc() async {
    final location = ref.read(locationProvider);

    if (location.isMockLocation) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Phát hiện Giả Lập GPS!',
        message: 'Hệ thống chống gian lận từ chối ghi nhận thao tác.',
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

    setState(() {
      _hasResult = true;
      _isProcessingCatch = false;
    });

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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                success
                    ? Icons.check_circle_rounded
                    : (fled
                          ? Icons.directions_run_rounded
                          : Icons.cancel_rounded),
                color: success
                    ? GameColors.successGreen
                    : GameColors.warningRed,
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
                    color: GameColors.successGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: GameColors.successGreen.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: const [
                      Icon(
                        Icons.military_tech_rounded,
                        color: GameColors.dtuSecondary,
                        size: 22,
                      ),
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
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: success
                    ? GameColors.dtuPrimary
                    : Colors.grey.shade700,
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

    return GestureDetector(
      onPanStart: (details) {
        if (_isNetFlying || _isProcessingCatch || _hasResult) return;
        setState(() {
          _panStartPos = details.localPosition;
          _dragPos = details.localPosition;
        });
      },
      onPanUpdate: (details) {
        if (_isNetFlying || _isProcessingCatch || _hasResult) return;
        setState(() => _dragPos = details.localPosition);
      },
      onPanEnd: (details) {
        if (_isNetFlying ||
            _isProcessingCatch ||
            _hasResult ||
            _dragPos == null ||
            _panStartPos == null)
          return;

        final dragDelta = _dragPos! - _panStartPos!;

        if (dragDelta.distance < 20) {
          setState(() {
            _dragPos = null;
            _panStartPos = null;
          });
          return;
        }

        double flickVx = dragDelta.dx * 0.18;
        double flickVy = dragDelta.dy * 0.18;

        flickVx = flickVx.clamp(-15.0, 15.0);
        flickVy = flickVy.clamp(-20.0, -6.0);

        setState(() {
          _isNetFlying = true;
          _netPos = _launcherPos;
          _netVelocity = Offset(flickVx, flickVy);
          _dragPos = null;
          _panStartPos = null;
        });
      },
      onPanCancel: () {
        _resetNet();
      },
      child: Scaffold(
        backgroundColor: GameColors.background,
        appBar: AppBar(
          backgroundColor: GameColors.surface,
          elevation: 0,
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
          actions: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: rarityColor.withValues(alpha: 0.2),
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
            RepaintBoundary(
              child: CustomPaint(
                size: Size(size.width, size.height),
                painter: _ArenaPainter(
                  coPos: _coPos,
                  coRadius: _coRadius,
                  coColor: rarityColor,
                  coAngle: _coAngle,
                  flapTime: _flapTime,
                  launcherPos: _launcherPos,
                  panStartPos: _panStartPos, // <-- TRUYỀN THÊM VÀO ĐÂY
                  dragPos: _dragPos,
                  netPos: _netPos,
                  netVelocity: _netVelocity,
                  netRadius: _netRadius,
                  isNetFlying: _isNetFlying,
                  isProcessingCatch: _isProcessingCatch,
                ),
              ),
            ),

            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: GameColors.surface.withValues(alpha: 0.9),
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

            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  if (!_isNetFlying && !_isProcessingCatch && _dragPos == null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Vuốt chuột từ dưới lên trên để BẮN LƯỚI!',
                        style: TextStyle(
                          color: GameColors.dtuSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),

                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          GameColors.dtuSecondary.withValues(alpha: 0.4),
                          GameColors.dtuPrimary.withValues(alpha: 0.8),
                        ],
                      ),
                      border: Border.all(
                        color: GameColors.dtuSecondary,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: GameColors.dtuSecondary.withValues(alpha: 0.5),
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
                ],
              ),
            ),

            if (_isProcessingCatch)
              Container(
                color: Colors.black45,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      CircularProgressIndicator(color: GameColors.dtuSecondary),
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

class _ArenaPainter extends CustomPainter {
  final Offset coPos;
  final double coRadius;
  final Color coColor;
  final double coAngle;
  final double flapTime;

  final Offset launcherPos;
  final Offset? panStartPos; // <-- THÊM BIẾN NÀY
  final Offset? dragPos;
  final Offset? netPos;
  final Offset? netVelocity;
  final double netRadius;
  final bool isNetFlying;
  final bool isProcessingCatch;

  _ArenaPainter({
    required this.coPos,
    required this.coRadius,
    required this.coColor,
    required this.coAngle,
    required this.flapTime,
    required this.launcherPos,
    this.panStartPos, // <-- THÊM VÀO CONSTRUCTOR
    this.dragPos,
    this.netPos,
    this.netVelocity,
    required this.netRadius,
    required this.isNetFlying,
    required this.isProcessingCatch,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1.0;
    const gridSize = 40.0;
    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    _drawTargetCo(canvas);

    // Vẽ đường ngắm nếu đang kéo
    if (dragPos != null && panStartPos != null) {
      _drawAimTrajectory(canvas);
    }

    if (netPos != null) {
      _drawNet(canvas, netPos!);
    }
  }

  void _drawTargetCo(Canvas canvas) {
    final glowPaint = Paint()
      ..color = coColor.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(coPos, coRadius + 6, glowPaint);

    canvas.save();
    canvas.translate(coPos.dx, coPos.dy);
    canvas.rotate(coAngle + math.pi / 2);

    double wingFlap = 1.0 + math.sin(flapTime) * 0.15;
    canvas.scale(1.0, wingFlap);

    final bodyPaint = Paint()..color = coColor;
    canvas.drawCircle(Offset.zero, coRadius, bodyPaint);

    final darkPaint = Paint()..color = Colors.black87;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: coRadius * 1.3, height: 12),
        const Radius.circular(6),
      ),
      darkPaint,
    );

    final outlinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(Offset.zero, coRadius, outlinePaint);
    canvas.restore();
  }

  void _drawAimTrajectory(Canvas canvas) {
    // 1. Vẽ một đường thẳng nối từ nút bấm đến con trỏ chuột để dễ hình dung
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 1.5;
    canvas.drawLine(launcherPos, dragPos!, linePaint);

    // Vẽ một vòng tròn nhỏ tại vị trí con trỏ chuột
    final dotPaint = Paint()..color = GameColors.dtuSecondary;
    canvas.drawCircle(dragPos!, 4, dotPaint);

    // 2. Tính toán vector kéo THỰC TẾ (giống hệt logic ném lưới)
    final dragDelta = dragPos! - panStartPos!;
    double vx = dragDelta.dx * 0.18;
    double vy = dragDelta.dy * 0.18;

    final aimPaint = Paint()
      ..color = GameColors.dtuSecondary.withValues(alpha: 0.8)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    double simX = launcherPos.dx;
    double simY = launcherPos.dy;
    final path = Path()..moveTo(simX, simY);

    for (int i = 0; i < 20; i++) {
      simX += vx * 2;
      simY += vy * 2;
      vy += 0.35 * 2; // Giả lập trọng lực
      path.lineTo(simX, simY);
    }

    // Vẽ nét đứt
    final dashPath = _dashPath(path, dashWidth: 6, dashSpace: 4);
    canvas.drawPath(dashPath, aimPaint);
  }

  Path _dashPath(
    Path source, {
    required double dashWidth,
    required double dashSpace,
  }) {
    final Path dest = Path();
    for (final PathMetric metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        dest.addPath(
          metric.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }
    return dest;
  }

  void _drawNet(Canvas canvas, Offset pos) {
    final netPaint = Paint()
      ..color = GameColors.dtuSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final fillPaint = Paint()
      ..color = GameColors.dtuSecondary.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(pos, netRadius, fillPaint);
    canvas.drawCircle(pos, netRadius, netPaint);

    final meshPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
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
  bool shouldRepaint(covariant _ArenaPainter oldDelegate) {
    return oldDelegate.coPos != coPos ||
        oldDelegate.netPos != netPos ||
        oldDelegate.dragPos != dragPos ||
        oldDelegate.flapTime != flapTime;
  }
}
