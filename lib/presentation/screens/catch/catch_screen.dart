import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/repositories/catch_repository.dart';
import '../../../logic/catch/co_behavior.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/spawn_provider.dart';

enum ThrowQuality { nice, great, perfect }

class CatchScreen extends ConsumerStatefulWidget {
  final ActiveSpawn spawn;

  const CatchScreen({super.key, required this.spawn});

  @override
  ConsumerState<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends ConsumerState<CatchScreen>
    with TickerProviderStateMixin {
  late AnimationController _gameLoopController;
  late AnimationController _ringController;
  late AnimationController _struggleShakeController;
  final CatchRepository _catchRepository = CatchRepository();

  late CoBehavior _behavior;

  // Arena & Cò Physics
  Offset _coPos = const Offset(180, 160);
  Offset _coVelocity = const Offset(2.0, 1.2);
  final double _coRadius = 40.0;
  bool _isFlipped = false;
  double _wingFlapPhase = 0.0;

  // Cò State Machine
  bool _isPerching = false;
  double _perchTimer = 0.0;
  double _alertness = 0.0; // 0.0 -> 1.0
  String? _speechBubble;
  Timer? _speechTimer;

  // Boss formula particles
  final List<Offset> _formulaOffsets = [];
  final List<String> _mathFormulas = ['y + tot = 10', 'Casio 580', '∫ f(x)dx', 'lim x→∞', '2ε = ?'];

  // Net Launcher Physics
  Offset _launcherPos = const Offset(0, 0);
  Offset? _dragPos;
  double _dragDuration = 0.0;
  Offset? _netPos;
  Offset? _netVelocity;
  double _netRadius = 36.0;
  bool _isNetFlying = false;

  // Catch & Struggle State
  ThrowQuality? _lastThrowQuality;
  double _lastCatchBonus = 0.0;
  bool _isStruggling = false;
  double _struggleProgress = 0.5; // 0.0 (escaped) -> 1.0 (secured)
  double _struggleTimeRemaining = 4.0;
  bool _isProcessingCatch = false;
  bool _hasResult = false;

  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _behavior = CoBehavior.of(widget.spawn.coType);

    // Initial dialogue
    _showRandomSpeech(_behavior.idleLines);

    // Setup 60fps physics loop
    _gameLoopController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_updatePhysics);
    _gameLoopController.repeat();

    // Precision Catch Ring Controller (oscillates 1.0 -> 0.25 -> 1.0)
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    // Struggle shake controller
    _struggleShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    );

    // Random math particle offsets for boss
    for (int i = 0; i < 4; i++) {
      _formulaOffsets.add(Offset(_random.nextDouble() * 60 - 30, _random.nextDouble() * 60 - 30));
    }
  }

  @override
  void dispose() {
    _speechTimer?.cancel();
    _gameLoopController.dispose();
    _ringController.dispose();
    _struggleShakeController.dispose();
    super.dispose();
  }

  void _showSpeech(String text, {Duration duration = const Duration(seconds: 3)}) {
    if (!mounted) return;
    setState(() {
      _speechBubble = text;
    });
    _speechTimer?.cancel();
    _speechTimer = Timer(duration, () {
      if (mounted) {
        setState(() {
          _speechBubble = null;
        });
      }
    });
  }

  void _showRandomSpeech(List<String> pool) {
    if (pool.isEmpty) return;
    final line = pool[_random.nextInt(pool.length)];
    _showSpeech(line);
  }

  void _updatePhysics() {
    if (!mounted || _isProcessingCatch || _hasResult) return;

    final media = MediaQuery.of(context);
    final arenaWidth = media.size.width;
    final arenaHeight = media.size.height * 0.58;
    const topMargin = 70.0;
    const dt = 1.0 / 60.0;

    // Wing flap animation
    _wingFlapPhase += dt * 8.0;

    // 1. Cò State Machine & Movement
    if (!_isStruggling) {
      if (_isPerching) {
        _perchTimer -= dt;
        if (_perchTimer <= 0) {
          _isPerching = false;
          // Resume flight with a new velocity
          final angle = _random.nextDouble() * 2 * math.pi;
          _coVelocity = Offset(math.cos(angle) * 2.0, math.sin(angle) * 1.5);
          _showRandomSpeech(_behavior.idleLines);
        }
      } else {
        // Roll for perching chance
        if (_random.nextDouble() < _behavior.perchChancePerSec * dt) {
          _isPerching = true;
          _perchTimer = _behavior.perchMin +
              _random.nextDouble() * (_behavior.perchMax - _behavior.perchMin);
          _showRandomSpeech(_behavior.perchLines);
        }

        // Roll for erratic dash (high rarity Cò)
        if (_random.nextDouble() < _behavior.dashChancePerSec * dt) {
          _coVelocity = Offset(
            (_random.nextDouble() * 8.0 - 4.0),
            (_random.nextDouble() * 6.0 - 3.0),
          );
        }

        // Alertness build-up while aiming
        if (_dragPos != null) {
          _dragDuration += dt;
          _alertness = (_alertness + _behavior.alertRate * dt).clamp(0.0, 1.0);
          if (_alertness >= 0.8 && _speechBubble == null) {
            _showRandomSpeech(_behavior.alertLines);
          }
          if (_alertness >= 1.0) {
            // Startled! Dash away rapidly
            _coVelocity = Offset(
              (_coVelocity.dx.sign * -1) * 4.5,
              (_random.nextDouble() * 4 - 2),
            );
            _alertness = 0.3; // reset partially
          }
        } else {
          _dragDuration = 0.0;
          _alertness = (_alertness - dt * 0.3).clamp(0.0, 1.0);
        }

        // Natural curved flight (Sine-wave wave perpendicular to movement)
        final speedMultiplier = widget.spawn.coType?.moveSpeed ?? 1.0;
        final curveOffset = math.sin(_wingFlapPhase) * 0.8;

        double nextX = _coPos.dx + (_coVelocity.dx * speedMultiplier * 1.3);
        double nextY = _coPos.dy + (_coVelocity.dy * speedMultiplier * 1.3) + curveOffset;

        double vx = _coVelocity.dx;
        double vy = _coVelocity.dy;

        // Arena boundary bounce
        if (nextX - _coRadius < 16) {
          nextX = 16 + _coRadius;
          vx = vx.abs() + (_random.nextDouble() * 0.5);
        } else if (nextX + _coRadius > arenaWidth - 16) {
          nextX = arenaWidth - 16 - _coRadius;
          vx = -vx.abs() - (_random.nextDouble() * 0.5);
        }

        if (nextY - _coRadius < topMargin) {
          nextY = topMargin + _coRadius;
          vy = vy.abs() + (_random.nextDouble() * 0.5);
        } else if (nextY + _coRadius > arenaHeight) {
          nextY = arenaHeight - _coRadius;
          vy = -vy.abs() - (_random.nextDouble() * 0.5);
        }

        _coPos = Offset(nextX, nextY);
        _coVelocity = Offset(vx, vy);

        // Update flip direction based on velocity
        final naturalFacingRight = widget.spawn.coType?.spriteFacesRight ?? false;
        if (vx.abs() > 0.3) {
          _isFlipped = naturalFacingRight ? (vx < 0) : (vx > 0);
        }
      }
    }

    // 2. Net flight physics with gravity arc & expansion
    if (_isNetFlying && _netPos != null && _netVelocity != null) {
      // Parabolic gravity slightly pulls downwards
      final vy = _netVelocity!.dy + 0.22;
      final newNetPos = Offset(_netPos!.dx + _netVelocity!.dx, _netPos!.dy + vy);
      _netVelocity = Offset(_netVelocity!.dx, vy);

      // Net widens as it approaches target
      _netRadius = math.min(_netRadius + 0.35, 52.0);

      // Check collision between Net and Cò
      final dist = (newNetPos - _coPos).distance;
      if (dist < (_netRadius + _coRadius) * 0.85) {
        _onNetHit();
        return;
      }

      // Check out of bounds
      if (newNetPos.dy < topMargin - 20 ||
          newNetPos.dx < 0 ||
          newNetPos.dx > arenaWidth ||
          newNetPos.dy > arenaHeight + 80) {
        _resetNet();
      } else {
        _netPos = newNetPos;
      }
    }

    // 3. Struggle Phase (Tug-of-War)
    if (_isStruggling) {
      _struggleTimeRemaining -= dt;
      // Cò's struggle drags progress down
      _struggleProgress -= _behavior.struggleStrength * dt;

      if (_struggleProgress <= 0.0 || _struggleTimeRemaining <= 0.0) {
        // Cò escaped the net!
        _onCoEscaped();
        return;
      }

      if (_struggleProgress >= 1.0) {
        // Successfully secured!
        _onCatchSecured();
        return;
      }
    }

    setState(() {});
  }

  void _onNetHit() {
    HapticFeedback.heavyImpact();

    // Determine Throw Quality based on Precision Catch Ring
    final ringValue = _ringController.value; // 0.0 (smallest) -> 1.0 (largest)
    ThrowQuality quality;
    double bonus;

    if (ringValue < 0.35) {
      quality = ThrowQuality.perfect;
      bonus = 0.35;
    } else if (ringValue < 0.65) {
      quality = ThrowQuality.great;
      bonus = 0.20;
    } else {
      quality = ThrowQuality.nice;
      bonus = 0.10;
    }

    _lastThrowQuality = quality;
    _lastCatchBonus = bonus;

    // Boss shield check: Cò Thi Hộ deflecting Nice throws
    if (_behavior.requiresGreatShot && quality == ThrowQuality.nice) {
      HapticFeedback.vibrate();
      _showSpeech('Giấy thi chắn rồi nhé! Cần Great Shot trở lên!');
      _resetNet();
      return;
    }

    // Enter Struggle Phase!
    setState(() {
      _isNetFlying = false;
      _isStruggling = true;
      _struggleProgress = 0.50 + (quality == ThrowQuality.perfect ? 0.25 : 0.10);
      _struggleTimeRemaining = 4.0;
    });

    _struggleShakeController.repeat(reverse: true);
    _showRandomSpeech(_behavior.struggleLines);
  }

  void _reelInTap() {
    if (!_isStruggling || _isProcessingCatch) return;

    HapticFeedback.lightImpact();
    setState(() {
      _struggleProgress = math.min(_struggleProgress + 0.12, 1.0);
    });

    if (_struggleProgress >= 1.0) {
      _onCatchSecured();
    }
  }

  void _onCatchSecured() {
    _struggleShakeController.stop();
    setState(() {
      _isStruggling = false;
      _isProcessingCatch = true;
    });

    HapticFeedback.mediumImpact();
    _showRandomSpeech(_behavior.caughtLines);
    _triggerCatchRpc(_lastCatchBonus);
  }

  void _onCoEscaped() {
    _struggleShakeController.stop();
    HapticFeedback.vibrate();
    setState(() {
      _isStruggling = false;
      _hasResult = true;
    });

    _showFeedbackDialog(
      success: false,
      fled: true,
      title: 'CÒ XÉ LƯỚI TẨU THOÁT!',
      message: '${widget.spawn.coType?.name ?? "Cò"} đã giãy giụa quá mạnh và bay mất! Hãy tap nhanh hơn ở lần sau!',
    );
  }

  void _resetNet() {
    setState(() {
      _isNetFlying = false;
      _netPos = null;
      _netVelocity = null;
      _netRadius = 36.0;
    });
  }

  Future<void> _triggerCatchRpc(double catchBonus) async {
    final location = ref.read(locationProvider);

    // Anti-cheat verification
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
        message: 'Bạn phải ở trong phạm vi khuôn viên DTU.',
      );
      return;
    }

    final result = await _catchRepository.catchCo(
      spawn: widget.spawn,
      userLat: location.currentPosition.latitude,
      userLng: location.currentPosition.longitude,
      catchBonus: catchBonus,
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
              if (_lastThrowQuality != null && success) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getQualityColor(_lastThrowQuality!).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _getQualityColor(_lastThrowQuality!)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stars_rounded, color: _getQualityColor(_lastThrowQuality!), size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'Cú ném: ${_getQualityLabel(_lastThrowQuality!)} (+${(_lastCatchBonus * 100).toInt()}%)',
                        style: TextStyle(
                          color: _getQualityColor(_lastThrowQuality!),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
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
                      Expanded(
                        child: Text(
                          '+1 Điểm thành tích bắt Cò DTU',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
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

  Color _getQualityColor(ThrowQuality q) {
    switch (q) {
      case ThrowQuality.perfect:
        return GameColors.dtuSecondary;
      case ThrowQuality.great:
        return GameColors.dtuAccent;
      case ThrowQuality.nice:
        return GameColors.successGreen;
    }
  }

  String _getQualityLabel(ThrowQuality q) {
    switch (q) {
      case ThrowQuality.perfect:
        return 'PERFECT!';
      case ThrowQuality.great:
        return 'GREAT!';
      case ThrowQuality.nice:
        return 'NICE!';
    }
  }

  @override
  Widget build(BuildContext context) {
    final coType = widget.spawn.coType;
    final rarityColor = GameColors.getRarityColor(coType?.rarity);
    final size = MediaQuery.of(context).size;
    _launcherPos = Offset(size.width / 2, size.height * 0.78);

    final ringProgress = _ringController.value;
    final ringRadius = _coRadius * (0.8 + ringProgress * 1.4);

    return Scaffold(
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
          // 1. Cyber Grid Background & Projectile Canvas
          CustomPaint(
            size: Size(size.width, size.height),
            painter: _ArenaPainter(
              launcherPos: _launcherPos,
              dragPos: _dragPos,
              netPos: _netPos,
              netRadius: _netRadius,
              isNetFlying: _isNetFlying,
            ),
          ),

          // 2. HUD Info Banner (Top)
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: GameColors.surface.withOpacity(0.92),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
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
                    'Tỉ lệ cơ bản',
                    '${(((coType?.baseCatchRate ?? 0.5) * 100).toInt())}%',
                    GameColors.dtuAccent,
                  ),
                  _hudItem(
                    Icons.shield_outlined,
                    'Cảnh giác',
                    _isPerching
                        ? 'Đang đậu'
                        : (_alertness > 0.6 ? 'Báo động!' : 'Bình thường'),
                    _alertness > 0.6 ? GameColors.warningRed : GameColors.dtuSecondary,
                  ),
                ],
              ),
            ),
          ),

          // 3. Realistic 3D Cò Target Sprite + Catch Ring + Shadow + Speech
          Positioned(
            left: _coPos.dx - 55,
            top: _coPos.dy - 65,
            child: SizedBox(
              width: 110,
              height: 130,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Drop Shadow on Floor
                  Positioned(
                    bottom: 0,
                    child: Container(
                      width: 54,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.25),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Concentric Catch Ring (Active while dragging/aiming)
                  if (_dragPos != null && !_isNetFlying && !_isStruggling) ...[
                    // Outer static guide ring
                    Container(
                      width: _coRadius * 2.2,
                      height: _coRadius * 2.2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                    ),
                    // Inner shrinking precision ring
                    Container(
                      width: ringRadius * 2,
                      height: ringRadius * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ringProgress < 0.35
                              ? GameColors.dtuSecondary
                              : (ringProgress < 0.65
                                  ? GameColors.dtuAccent
                                  : GameColors.successGreen),
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (ringProgress < 0.35
                                    ? GameColors.dtuSecondary
                                    : GameColors.dtuAccent)
                                .withOpacity(0.4),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Cò Sprite Image with Wing Bobbing & Horizontal Flip
                  AnimatedBuilder(
                    animation: _gameLoopController,
                    builder: (context, child) {
                      final bobY = math.sin(_wingFlapPhase) * 4.0;
                      return Transform.translate(
                        offset: Offset(0, bobY),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..scale(_isFlipped ? -1.0 : 1.0, 1.0),
                          child: Image.asset(
                            coType?.spriteAsset ?? 'assets/images/co/co_tan_sinh_vien.png',
                            width: 95,
                            height: 105,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, __, ___) => CircleAvatar(
                              radius: _coRadius,
                              backgroundColor: rarityColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  // Boss floating math formulas
                  if (_behavior.throwsFormulaFog)
                    ...List.generate(_formulaOffsets.length, (idx) {
                      return Positioned(
                        left: 55 + _formulaOffsets[idx].dx,
                        top: 40 + _formulaOffsets[idx].dy,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _mathFormulas[idx % _mathFormulas.length],
                            style: const TextStyle(
                              color: Colors.yellowAccent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }),

                  // Speech Bubble above Head
                  if (_speechBubble != null)
                    Positioned(
                      top: -38,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black45,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          _speechBubble!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                  // Net Overlay when Struggling
                  if (_isStruggling)
                    AnimatedBuilder(
                      animation: _struggleShakeController,
                      builder: (context, child) {
                        final shake = (_struggleShakeController.value - 0.5) * 8.0;
                        return Transform.translate(
                          offset: Offset(shake, 0),
                          child: Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: GameColors.dtuSecondary.withOpacity(0.35),
                              border: Border.all(
                                color: GameColors.dtuSecondary,
                                width: 3,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.grid_on_rounded,
                                color: Colors.white,
                                size: 50,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),

          // 4. Struggle Tug-of-War Overlay at Bottom
          if (_isStruggling)
            Positioned(
              bottom: 30,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: GameColors.surface.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: GameColors.dtuSecondary, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: GameColors.dtuSecondary.withOpacity(0.3),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'CÒ ĐANG GIÃY LƯỚI!',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Còn ${_struggleTimeRemaining.toStringAsFixed(1)}s',
                          style: const TextStyle(
                            color: Colors.orangeAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: _struggleProgress.clamp(0.0, 1.0),
                        minHeight: 18,
                        backgroundColor: Colors.grey.shade800,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _struggleProgress > 0.6
                              ? GameColors.successGreen
                              : (_struggleProgress > 0.3
                                  ? GameColors.dtuSecondary
                                  : GameColors.warningRed),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Tap Rapidly Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _reelInTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: GameColors.dtuSecondary,
                          foregroundColor: Colors.black87,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 6,
                        ),
                        icon: const Icon(Icons.touch_app_rounded, size: 28),
                        label: const Text(
                          'NHẤP LIÊN TỤC ĐỂ THU LƯỚI!',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 5. Normal Bottom Launcher Control
          if (!_isStruggling && !_isNetFlying && !_isProcessingCatch)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _dragPos != null
                          ? 'Căn vòng nhỏ sát tâm: ${_getQualityLabel(_lastThrowQuality ?? ThrowQuality.nice)}'
                          : 'Kéo lùi để nhắm & Thả tay để BẮN LƯỚI!',
                      style: const TextStyle(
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
                      HapticFeedback.selectionClick();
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
                      double flickVx = -dragDelta.dx * 0.22;
                      double flickVy = -dragDelta.dy * 0.25;

                      if (flickVy > -6.0) flickVy = -12.0;

                      HapticFeedback.mediumImpact();

                      setState(() {
                        _isNetFlying = true;
                        _netPos = _launcherPos;
                        _netVelocity = Offset(flickVx.clamp(-8.0, 8.0), flickVy);
                        _dragPos = null;
                      });
                    },
                    child: Container(
                      width: 95,
                      height: 95,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            GameColors.dtuSecondary.withOpacity(0.4),
                            GameColors.dtuPrimary.withOpacity(0.85),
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

          // 6. Processing overlay
          if (_isProcessingCatch)
            Container(
              color: Colors.black54,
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

/// Custom 2D Canvas Painter for rendering trajectory and flying net
class _ArenaPainter extends CustomPainter {
  final Offset launcherPos;
  final Offset? dragPos;
  final Offset? netPos;
  final double netRadius;
  final bool isNetFlying;

  _ArenaPainter({
    required this.launcherPos,
    this.dragPos,
    this.netPos,
    required this.netRadius,
    required this.isNetFlying,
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

    // 2. Render Aim Trajectory if dragging
    if (dragPos != null) {
      _drawAimTrajectory(canvas);
    }

    // 3. Render Flying Net
    if (netPos != null) {
      _drawNet(canvas, netPos!);
    }
  }

  void _drawAimTrajectory(Canvas canvas) {
    final aimPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.8)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final dragDelta = dragPos! - const Offset(50, 50);
    final targetAim = launcherPos - Offset(dragDelta.dx * 3.0, dragDelta.dy * 3.5);

    // Dotted parabolic aim line
    canvas.drawLine(launcherPos, targetAim, aimPaint);
    canvas.drawCircle(targetAim, 8, aimPaint..style = PaintingStyle.fill);
  }

  void _drawNet(Canvas canvas, Offset pos) {
    final netPaint = Paint()
      ..color = GameColors.dtuSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    final fillPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.25)
      ..style = PaintingStyle.fill;

    // Outer ring
    canvas.drawCircle(pos, netRadius, fillPaint);
    canvas.drawCircle(pos, netRadius, netPaint);

    // Mesh Grid Pattern
    final meshPaint = Paint()
      ..color = Colors.white.withOpacity(0.7)
      ..strokeWidth = 1.2;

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
