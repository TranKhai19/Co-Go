import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/game_colors.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/repositories/catch_repository.dart';
import '../../../logic/catch/co_behavior.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/collection_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/spawn_provider.dart';
import '../../widgets/ui_kit.dart';
import 'widgets/classroom_background.dart';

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

    // 2. Net flight physics & direct expansion
    if (_isNetFlying && _netPos != null && _netVelocity != null) {
      final newNetPos = Offset(_netPos!.dx + _netVelocity!.dx, _netPos!.dy + _netVelocity!.dy);

      // Net widens smoothly as it approaches target
      _netRadius = math.min(_netRadius + 0.6, 56.0);

      // Check collision between Net and Cò (with generous magnetic snap)
      final dist = (newNetPos - _coPos).distance;
      if (dist < (_netRadius + _coRadius) * 0.95 || dist < 65.0) {
        _onNetHit();
        return;
      }

      // Check out of bounds (only reset when the net flies off the entire screen)
      if (newNetPos.dy < -80 ||
          newNetPos.dy > media.size.height + 80 ||
          newNetPos.dx < -80 ||
          newNetPos.dx > arenaWidth + 80) {
        _resetNet();
      } else {
        _netPos = newNetPos;
      }
    }

    // 3. Struggle Phase (Tug-of-War)
    if (_isStruggling) {
      _struggleTimeRemaining -= dt;
      // Cò's struggle drags progress down gently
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

  void _fireNetAt(Offset target) {
    if (_isNetFlying || _isProcessingCatch || _isStruggling || _hasResult) return;

    // Direct vector towards target
    Offset delta = target - _launcherPos;
    double dist = delta.distance;

    // If tapped right on the launcher pod or below, shoot directly towards the Cò!
    if (dist < 30 || delta.dy >= 0) {
      delta = _coPos - _launcherPos;
      dist = delta.distance;
    }

    if (dist < 10) return;

    final unit = delta / dist;
    // Snappy projectile speed (at least 20px/frame, reaching target in ~16 frames)
    final speed = math.max(20.0, dist / 16.0);
    final vx = unit.dx * speed;
    final vy = unit.dy * speed;

    HapticFeedback.mediumImpact();

    setState(() {
      _isNetFlying = true;
      _netPos = _launcherPos;
      _netVelocity = Offset(vx, vy);
      _netRadius = 30.0;
      _dragPos = null;
    });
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
    } else if (ringValue < 0.70) {
      quality = ThrowQuality.great;
      bonus = 0.20;
    } else {
      quality = ThrowQuality.nice;
      bonus = 0.10;
    }

    _lastThrowQuality = quality;
    _lastCatchBonus = bonus;

    final throwBonusProgress = quality == ThrowQuality.perfect
        ? 0.25
        : (quality == ThrowQuality.great ? 0.12 : 0.0);

    // Enter Struggle Phase scaled to Cò rarity!
    setState(() {
      _isNetFlying = false;
      _netPos = _coPos;
      _isStruggling = true;
      _struggleProgress = (_behavior.initialStruggleBase + throwBonusProgress).clamp(0.15, 0.95);
      _struggleTimeRemaining = _behavior.struggleDuration;
    });

    _struggleShakeController.repeat(reverse: true);
    _showRandomSpeech(_behavior.struggleLines);
  }

  void _reelInTap() {
    if (!_isStruggling || _isProcessingCatch || _hasResult) return;

    if (_behavior.struggleStrength >= 0.3) {
      HapticFeedback.heavyImpact();
    } else if (_behavior.struggleStrength >= 0.18) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    setState(() {
      _struggleProgress = math.min(_struggleProgress + _behavior.playerTapGain, 1.0);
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
    _triggerCatchRpc(_lastCatchBonus, minigameWon: true);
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

  Future<void> _triggerCatchRpc(double catchBonus, {bool minigameWon = true}) async {
    final location = ref.read(locationProvider);
    // Anti-cheat & Geofence verification
    if (location.isMockLocation) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Phát hiện Giả Lập GPS!',
        message: 'Hệ thống chống gian lận từ chối ghi nhận thao tác.',
      );
      return;
    }

    if (!location.hasRealGpsFix || location.isOutOfCampus) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Ngoài Khuôn Viên Trường!',
        message: 'Bạn phải ở trong phạm vi khuôn viên DTU và có GPS thực tế để bắt Cò.',
      );
      return;
    }

    // Kiểm tra đồng nhất cơ sở (Quang Trung vs 120 Hoàng Minh Thảo)
    final userCampus = location.currentCampus ?? GeoUtils.getNearestCampus(location.currentPosition);
    final spawnCampus = GeoUtils.getNearestCampus(widget.spawn.coordinates);
    if (userCampus.id != spawnCampus.id) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Sai Cơ Sở!',
        message: 'Bạn đang ở ${userCampus.name}, không thể bắt Cò tại ${spawnCampus.name}.',
      );
      return;
    }

    // Kiểm tra bán kính 5m nghiêm ngặt
    final distance = GeoUtils.distanceMeters(location.currentPosition, widget.spawn.coordinates);
    if (distance > AppConfig.spawnVisibilityRadiusMeters) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Ngoài Bán Kính 5m!',
        message: 'Mục tiêu ở cách bạn ${GeoUtils.formatDistance(distance)}. Hãy lại gần trong bán kính 5m để bắt Cò.',
      );
      return;
    }

    final userLat = location.currentPosition.latitude;
    final userLng = location.currentPosition.longitude;

    final result = await _catchRepository.catchCo(
      spawn: widget.spawn,
      userLat: userLat,
      userLng: userLng,
      catchBonus: catchBonus,
      minigameWon: minigameWon,
    );

    if (!mounted) return;

    setState(() {
      _hasResult = true;
      _isProcessingCatch = false;
    });

    if (result.success) {
      final expEarned = widget.spawn.coType?.exp ?? 10;
      ref.read(authProvider.notifier).recordCatchSuccess(expEarned);
      ref.read(collectionProvider.notifier).unlockCo(widget.spawn.coTypeId);
      ref.read(spawnProvider.notifier).removeCaughtSpawn(widget.spawn.id);

      _showFeedbackDialog(
        success: true,
        fled: false,
        title: 'BẮT THÀNH CÔNG!',
        message: result.message,
      );
    } else {
      if (result.isAlreadyCaughtByOther) {
        ref.read(spawnProvider.notifier).removeCaughtSpawn(widget.spawn.id);
      }
      _showFeedbackDialog(
        success: false,
        fled: result.fled,
        isAlreadyCaughtByOther: result.isAlreadyCaughtByOther,
        title: result.isAlreadyCaughtByOther
            ? 'CHẬM TAY MẤT RỒI!'
            : (result.fled ? 'CÒ TẨU THOÁT!' : 'THẤT BẠI'),
        message: result.message,
      );
    }
  }

  void _showFeedbackDialog({
    required bool success,
    required bool fled,
    bool isAlreadyCaughtByOther = false,
    required String title,
    required String message,
  }) {
    final coType = widget.spawn.coType;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(22.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isAlreadyCaughtByOther) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt, size: 15, color: Color(0xFFD97706)),
                        SizedBox(width: 4),
                        Text(
                          'Đua tốc độ Realtime',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: success
                        ? GameColors.primary
                        : (isAlreadyCaughtByOther
                            ? const Color(0xFFD97706)
                            : GameColors.warningRed),
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
                const SizedBox(height: 14),

                // Mascot / Sprite illustration
                Container(
                  width: 130,
                  height: 130,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GameColors.getRarityTint(coType?.rarity),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    coType?.spriteAsset ?? 'assets/images/mascot/co_mascot.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(
                        Icons.flutter_dash,
                        color: GameColors.primary,
                        size: 64,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  coType?.name ?? 'Cò DTU',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: GameColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                RarityChip(rarity: coType?.rarity),
                const SizedBox(height: 16),

                if (success) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4DC),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.bolt_rounded, color: GameColors.accent, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '+${coType?.exp ?? 10} EXP',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFECEE),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.flutter_dash, color: GameColors.primary, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '+${coType?.cp ?? 180} CP',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: GameColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                if (!success) ...[
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: GameColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                ],

                PrimaryButton(
                  label: success
                      ? 'Xác nhận'
                      : (isAlreadyCaughtByOther ? 'Tìm chú Cò khác' : 'Quay về bản đồ'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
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

  Color _getResistanceColor() {
    switch (widget.spawn.coType?.rarity) {
      case 'boss':
        return GameColors.warningRed;
      case 'very_rare':
        return Colors.orangeAccent;
      case 'rare':
        return GameColors.dtuAccent;
      default:
        return GameColors.successGreen;
    }
  }

  void _onRetreatPressed() {
    if (_isStruggling) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: GameColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Rút lui khỏi trận?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Bạn đang giằng co với Cò! Nếu rút lui bây giờ, Cò sẽ trốn thoát.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Ở lại bắt', style: TextStyle(color: GameColors.dtuSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(backgroundColor: GameColors.warningRed),
              child: const Text('Rút lui', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final coType = widget.spawn.coType;
    final rarityColor = GameColors.getRarityColor(coType?.rarity);
    final size = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bodyHeight = size.height;
    _launcherPos = Offset(size.width / 2, bodyHeight - 72.0);

    final ringProgress = _ringController.value;
    final ringRadius = _coRadius * (0.8 + ringProgress * 1.4);

    // Lắng nghe Realtime: Nếu sinh viên khác nhanh tay bắt mất con Cò này trước
    ref.listen<SpawnState>(spawnProvider, (previous, next) {
      if (!_hasResult && !_isProcessingCatch) {
        final stillActive = next.spawns.any((s) => s.id == widget.spawn.id);
        if (!stillActive && mounted) {
          _hasResult = true;
          _showFeedbackDialog(
            success: false,
            fled: true,
            isAlreadyCaughtByOther: true,
            title: 'CHẬM TAY MẤT RỒI!',
            message: 'Bé ${coType?.name ?? 'Cò'} vừa bị một sinh viên khác nhanh tay bắt mất rồi!',
          );
        }
      }
    });

    return Scaffold(
      backgroundColor: GameColors.background,
      body: PopScope(
        canPop: !_isStruggling,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _onRetreatPressed();
        },
        child: Stack(
          children: [
            // 1. 2D Classroom / Lecture Hall Background (Giảng đường DTU)
            const Positioned.fill(
              child: ClassroomBackground2D(),
            ),

          // 2. Projectile Canvas (Laser trajectory & Flying Net)
          CustomPaint(
            size: Size(size.width, bodyHeight),
            painter: _ArenaPainter(
              launcherPos: _launcherPos,
              dragPos: _dragPos,
              netPos: _netPos,
              netRadius: _netRadius,
              isNetFlying: _isNetFlying,
            ),
          ),

          // 2. Full-Screen Interactive Touch & Aim Layer
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (details) {
                if (_isStruggling) {
                  _reelInTap();
                  return;
                }
                if (_isNetFlying || _isProcessingCatch || _hasResult) return;
                HapticFeedback.selectionClick();
                setState(() {
                  _dragPos = details.localPosition;
                });
              },
              onPanUpdate: (details) {
                if (_isStruggling) return;
                if (_isNetFlying || _isProcessingCatch || _hasResult) return;
                setState(() {
                  _dragPos = details.localPosition;
                });
              },
              onPanEnd: (details) {
                if (_isStruggling || _isNetFlying || _isProcessingCatch || _hasResult) return;
                if (_dragPos != null) {
                  _fireNetAt(_dragPos!);
                }
              },
              onPanCancel: () {
                setState(() {
                  _dragPos = null;
                });
              },
              onTapUp: (details) {
                if (_isStruggling) {
                  _reelInTap();
                } else if (!_isNetFlying && !_isProcessingCatch && !_hasResult) {
                  _fireNetAt(details.localPosition);
                }
              },
              child: const SizedBox.expand(),
            ),
          ),

          // 3. Top Status Bar (Mockup #6)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: _onRetreatPressed,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: GameColors.softShadow(0.1),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            coType?.name ?? 'Cò DTU',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: GameColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'CP ${(100 + widget.spawn.coTypeId.hashCode.abs() % 450)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                              color: GameColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          RarityChip(rarity: coType?.rarity, fontSize: 10),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const CircleIconButton(
                      icon: Icons.volume_up_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Realistic 3D Cò Target Sprite + Catch Ring + Shadow + Speech
          Positioned(
            left: _coPos.dx - 55,
            top: _coPos.dy - 65,
            child: IgnorePointer(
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
                        final shake = (_struggleShakeController.value - 0.5) * _behavior.shakeIntensity;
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
                  border: Border.all(color: _getResistanceColor(), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: _getResistanceColor().withOpacity(0.3),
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
                        Row(
                          children: [
                            const Text(
                              'LỰC KÉO: ',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _getResistanceColor().withOpacity(0.25),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _getResistanceColor(), width: 1.5),
                              ),
                              child: Text(
                                _behavior.resistanceLabel,
                                style: TextStyle(
                                  color: _getResistanceColor(),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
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

          // 5. Normal Bottom Launcher Control Pod (Mockup #6)
          if (!_isStruggling && !_isNetFlying && !_isProcessingCatch)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: GameColors.softShadow(0.08),
                      ),
                      child: Text(
                        _dragPos != null
                            ? 'Thả tay để PHÓNG LƯỚI!'
                            : 'Vuốt hoặc chạm để ném bóng!',
                        style: const TextStyle(
                          color: GameColors.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Left berry button
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: GameColors.softShadow(0.08),
                            ),
                            child: const Icon(
                              Icons.spa_rounded,
                              color: GameColors.primary,
                              size: 24,
                            ),
                          ),

                          // Center Pokeball / Net Pod
                          Container(
                            width: 86,
                            height: 86,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: GameColors.primary.withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Top Red half
                                ClipPath(
                                  clipper: _TopHalfClipper(),
                                  child: Container(
                                    width: 86,
                                    height: 86,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: GameColors.primaryGradient,
                                    ),
                                  ),
                                ),
                                // Center black divider line
                                Container(
                                  width: 86,
                                  height: 6,
                                  color: const Color(0xFF2D3748),
                                ),
                                // Center circular button
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                    border: Border.all(
                                      color: const Color(0xFF2D3748),
                                      width: 4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Right ball count
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: GameColors.softShadow(0.08),
                            ),
                            child: const Text(
                              'x15',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: GameColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
    // 1. Render Aim Trajectory if dragging
    if (dragPos != null) {
      _drawAimTrajectory(canvas);
    }

    // 2. Render Flying Net
    if (netPos != null) {
      _drawNet(canvas, netPos!);
    }
  }

  void _drawAimTrajectory(Canvas canvas) {
    final aimPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.9)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    // Direct laser guide line from launcher to target
    canvas.drawLine(launcherPos, dragPos!, aimPaint);

    // Crosshair target circle
    final targetPaint = Paint()
      ..color = GameColors.dtuSecondary
      ..style = PaintingStyle.fill;
    canvas.drawCircle(dragPos!, 7, targetPaint);

    final outerRingPaint = Paint()
      ..color = Colors.white.withOpacity(0.7)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(dragPos!, 22, outerRingPaint);
  }

  void _drawNet(Canvas canvas, Offset pos) {
    // 1. Outer cyan glow
    final glowPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.4)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10.0);
    canvas.drawCircle(pos, netRadius + 5, glowPaint);

    // 2. Translucent net body fill
    final fillPaint = Paint()
      ..color = GameColors.dtuSecondary.withOpacity(0.3)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, netRadius, fillPaint);

    // 3. Crisp outer border ring
    final netPaint = Paint()
      ..color = GameColors.dtuSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8;
    canvas.drawCircle(pos, netRadius, netPaint);

    // 4. Mesh Grid Pattern (with safe chord clamping)
    final meshPaint = Paint()
      ..color = Colors.white.withOpacity(0.85)
      ..strokeWidth = 1.4;

    for (double i = -netRadius + 8; i < netRadius; i += 12) {
      final chord = math.sqrt(math.max(0.0, netRadius * netRadius - i * i));
      canvas.drawLine(
        Offset(pos.dx + i, pos.dy - chord),
        Offset(pos.dx + i, pos.dy + chord),
        meshPaint,
      );
      canvas.drawLine(
        Offset(pos.dx - chord, pos.dy + i),
        Offset(pos.dx + chord, pos.dy + i),
        meshPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaPainter oldDelegate) => true;
}

class _TopHalfClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height / 2));
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

