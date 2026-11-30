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

  // Attempts Mechanics: 3 attempts for normal Cò, 5 attempts for Epic Boss
  late int _maxAttempts;
  late int _attemptsLeft;
  bool get _isEpicCo =>
      widget.spawn.coTypeId == 'co_thi_ho' ||
      widget.spawn.coType?.rarity == 'boss' ||
      widget.spawn.coType?.rarity == 'epic';

  // Enhanced Struggle Tapping & Combo Mechanics
  int _tapCombo = 0;
  DateTime? _lastTapTime;
  bool _isThrashing = false;
  int _tapsDuringThrash = 0;

  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _behavior = CoBehavior.of(widget.spawn.coType);

    // Initial attempts tuning: 3 for normal, 5 for Epic Boss
    _maxAttempts = _isEpicCo ? 5 : 3;
    _attemptsLeft = _maxAttempts;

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

      // Check out of bounds (fires miss when the net flies off the entire screen)
      if (newNetPos.dy < -80 ||
          newNetPos.dy > media.size.height + 80 ||
          newNetPos.dx < -80 ||
          newNetPos.dx > arenaWidth + 80) {
        _onAttemptFailed(wasEscape: false);
      } else {
        _netPos = newNetPos;
      }
    }

    // 3. Struggle Phase (Enhanced Dynamic Tug-of-War with Combos & Thrash)
    if (_isStruggling) {
      _struggleTimeRemaining -= dt;

      // Check combo decay if player stopped tapping for > 450ms
      if (_lastTapTime != null &&
          DateTime.now().difference(_lastTapTime!).inMilliseconds > 450) {
        if (_tapCombo > 0) {
          _tapCombo = math.max(0, _tapCombo - 1);
        }
      }

      // Periodically trigger "Cò Vùng Vẫy / Giãy Dữ Dội"
      final thrashCycle = _behavior.struggleDuration > 6.0 ? 2.5 : 2.0;
      final shouldThrash = (_struggleTimeRemaining % thrashCycle) < 0.85;
      if (shouldThrash && !_isThrashing) {
        _isThrashing = true;
        _tapsDuringThrash = 0;
        HapticFeedback.heavyImpact();
      } else if (!shouldThrash && _isThrashing) {
        _isThrashing = false;
      }

      // Cò pulls down harder during thrashing
      final thrashMultiplier = _isThrashing ? 1.55 : 1.0;
      _struggleProgress -= _behavior.struggleStrength * thrashMultiplier * dt;

      if (_struggleProgress <= 0.0 || _struggleTimeRemaining <= 0.0) {
        // Cò escaped this net attempt!
        _onAttemptFailed(wasEscape: true);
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
      _tapCombo = 0;
      _lastTapTime = null;
      _isThrashing = false;
      _tapsDuringThrash = 0;
    });

    _struggleShakeController.repeat(reverse: true);
    _showRandomSpeech(_behavior.struggleLines);
  }

  void _reelInTap([Offset? tapPos]) {
    if (!_isStruggling || _isProcessingCatch || _hasResult) return;

    final now = DateTime.now();
    if (_lastTapTime == null || now.difference(_lastTapTime!).inMilliseconds < 450) {
      _tapCombo++;
    } else {
      _tapCombo = 1;
    }
    _lastTapTime = now;

    // Combo Boost Multiplier:
    // Combo 1-4: 1.0x
    // Combo 5-9: 1.25x (Fast Tap)
    // Combo 10-19: 1.50x (Super Tap)
    // Combo 20+: 1.80x (Hyper Burst)
    double comboMultiplier = 1.0;
    if (_tapCombo >= 20) {
      comboMultiplier = 1.8;
      HapticFeedback.heavyImpact();
    } else if (_tapCombo >= 10) {
      comboMultiplier = 1.5;
      HapticFeedback.mediumImpact();
    } else if (_tapCombo >= 5) {
      comboMultiplier = 1.25;
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }

    double gain = _behavior.playerTapGain * comboMultiplier;

    // Thrash Counter: If player taps 3 times during Cò's thrash, break thrash and get STUN bonus!
    if (_isThrashing) {
      _tapsDuringThrash++;
      if (_tapsDuringThrash >= 3) {
        _isThrashing = false;
        gain += 0.08; // Stun bonus +8% progress
        HapticFeedback.heavyImpact();
      }
    }

    setState(() {
      _struggleProgress = math.min(_struggleProgress + gain, 1.0);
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

  void _onAttemptFailed({required bool wasEscape}) {
    _struggleShakeController.stop();
    HapticFeedback.vibrate();

    _attemptsLeft--;

    if (_attemptsLeft <= 0) {
      // Hết toàn bộ số lần thử -> Cò chạy mất và Thất bại bắt Cò
      setState(() {
        _isStruggling = false;
        _isNetFlying = false;
        _hasResult = true;
      });

      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'CÒ ĐÃ CHẠY MẤT!',
        message: 'Bạn đã hụt hết $_maxAttempts lần bắt. Chú ${widget.spawn.coType?.name ?? "Cò"} đã hoảng sợ bay mất rồi! Thất bại bắt Cò.',
      );
    } else {
      // Còn lượt thử -> Cho phép ngắm và phóng lại!
      setState(() {
        _isStruggling = false;
        _isNetFlying = false;
        _netPos = null;
        _netVelocity = null;
        _tapCombo = 0;
        _isThrashing = false;
      });

      final attemptsMsg = wasEscape
          ? 'Cò vừa xé lưới! Còn $_attemptsLeft/$_maxAttempts lượt bắt!'
          : 'Bắn hụt rồi! Còn $_attemptsLeft/$_maxAttempts lượt thử!';

      _showSpeech(attemptsMsg, duration: const Duration(seconds: 2));

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            attemptsMsg,
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.orange.shade800,
          duration: const Duration(milliseconds: 1500),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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

    // Kiểm tra phạm vi bắt nghiêm ngặt (≤ 2.0m)
    final distance = GeoUtils.distanceMeters(location.currentPosition, widget.spawn.coordinates);
    if (distance > AppConfig.maxCatchDistanceMeters) {
      _showFeedbackDialog(
        success: false,
        fled: true,
        title: 'Ngoài Phạm Vi Bắt!',
        message: 'Mục tiêu ở cách bạn ${GeoUtils.formatDistance(distance)}. Hãy lại gần trong phạm vi ${AppConfig.maxCatchDistanceMeters.toStringAsFixed(0)}m để bắt Cò.',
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
          backgroundColor: const Color(0xFF1E293B),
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
                  // Đã xử lý _reelInTap() trong onPanDown để tránh nhận double-tap mỗi lần chạm
                  return;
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'CP ${(100 + widget.spawn.coTypeId.hashCode.abs() % 450)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: GameColors.textMuted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              RarityChip(rarity: coType?.rarity, fontSize: 10),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // ATTEMPTS INDICATOR: 3 for normal, 5 for Epic Boss
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: _attemptsLeft == 1 ? Colors.red.shade50 : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _attemptsLeft == 1 ? Colors.red.shade300 : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _isEpicCo ? '👑 Sử thi: ' : 'Lượt bắt: ',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: _attemptsLeft == 1 ? Colors.red.shade700 : const Color(0xFF475569),
                                  ),
                                ),
                                for (int i = 0; i < _maxAttempts; i++) ...[
                                  Icon(
                                    i < _attemptsLeft
                                        ? Icons.gps_fixed_rounded
                                        : Icons.cancel_rounded,
                                    size: 13,
                                    color: i < _attemptsLeft
                                        ? (_isEpicCo ? const Color(0xFFEAB308) : const Color(0xFF0284C7))
                                        : Colors.grey.shade400,
                                  ),
                                  if (i < _maxAttempts - 1) const SizedBox(width: 2.5),
                                ],
                                const SizedBox(width: 4),
                                Text(
                                  '$_attemptsLeft/$_maxAttempts',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: _attemptsLeft == 1 ? Colors.red.shade700 : const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                        final shake = (_struggleShakeController.value - 0.5) *
                            (_isThrashing ? _behavior.shakeIntensity * 1.8 : _behavior.shakeIntensity);
                        return Transform.translate(
                          offset: Offset(shake, 0),
                          child: Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: (_isThrashing ? Colors.redAccent : GameColors.dtuSecondary)
                                  .withValues(alpha: _isThrashing ? 0.45 : 0.35),
                              border: Border.all(
                                color: _isThrashing ? Colors.redAccent : GameColors.dtuSecondary,
                                width: _isThrashing ? 4 : 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (_isThrashing ? Colors.redAccent : GameColors.dtuSecondary)
                                      .withValues(alpha: 0.6),
                                  blurRadius: _isThrashing ? 22 : 10,
                                ),
                              ],
                            ),
                            child: Center(
                              child: Icon(
                                _isThrashing ? Icons.flash_on_rounded : Icons.grid_on_rounded,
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

          // 4. Enhanced Struggle Tug-of-War Overlay at Bottom
          if (_isStruggling)
            Positioned(
              bottom: 26,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _isThrashing
                        ? Colors.redAccent
                        : (_struggleProgress >= 0.82 ? Colors.amberAccent : _getResistanceColor()),
                    width: _isThrashing ? 2.5 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_isThrashing ? Colors.redAccent : _getResistanceColor())
                          .withValues(alpha: _isThrashing ? 0.5 : 0.3),
                      blurRadius: _isThrashing ? 22 : 16,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Banner Cò Vùng Vẫy hoặc Khóa Lưới
                    if (_isThrashing)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade900,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.bolt, color: Colors.yellowAccent, size: 16),
                            SizedBox(width: 5),
                            Text(
                              'CÒ ĐANG VÙNG VẪY! BẤM LIÊN TỤC ĐỂ GIỮ LƯỚI!',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_struggleProgress >= 0.82)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade900,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.greenAccent),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lock_rounded, color: Colors.amberAccent, size: 15),
                            SizedBox(width: 5),
                            Text(
                              'VÙNG KHÓA LƯỚI! BẤM NHANH ĐỂ CHỐT CÒ!',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'LỰC KÉO:',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _getResistanceColor().withValues(alpha: 0.25),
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
                              if (_lastThrowQuality != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: _getQualityColor(_lastThrowQuality!).withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _getQualityColor(_lastThrowQuality!), width: 1.5),
                                  ),
                                  child: Text(
                                    _getQualityLabel(_lastThrowQuality!),
                                    style: TextStyle(
                                      color: _getQualityColor(_lastThrowQuality!),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              if (_tapCombo >= 5)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: _tapCombo >= 20
                                        ? Colors.red.shade900
                                        : (_tapCombo >= 10 ? Colors.purple.shade900 : Colors.orange.shade900),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: _tapCombo >= 20
                                          ? Colors.amberAccent
                                          : (_tapCombo >= 10 ? Colors.purpleAccent : Colors.orangeAccent),
                                    ),
                                  ),
                                  child: Text(
                                    'COMBO x$_tapCombo',
                                    style: TextStyle(
                                      color: _tapCombo >= 20 ? Colors.amberAccent : Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Còn ${_struggleTimeRemaining.toStringAsFixed(1)}s',
                          style: TextStyle(
                            color: _struggleTimeRemaining < 2.0 ? Colors.redAccent : Colors.orangeAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Progress Bar with Critical Glow
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: _struggleProgress.clamp(0.0, 1.0),
                        minHeight: 18,
                        backgroundColor: Colors.grey.shade800,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _struggleProgress >= 0.82
                              ? Colors.amberAccent
                              : (_struggleProgress > 0.6
                                  ? GameColors.successGreen
                                  : (_struggleProgress > 0.3
                                      ? GameColors.dtuSecondary
                                      : GameColors.warningRed)),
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
                          backgroundColor: _isThrashing
                              ? const Color(0xFFEF4444)
                              : (_tapCombo >= 10 ? const Color(0xFFF59E0B) : GameColors.dtuSecondary),
                          foregroundColor: _isThrashing ? Colors.white : Colors.black87,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 6,
                        ),
                        icon: Icon(
                          _isThrashing ? Icons.bolt_rounded : Icons.touch_app_rounded,
                          size: 26,
                        ),
                        label: Text(
                          _isThrashing
                              ? 'BẤM LIÊN TỤC PHÁ GIÃY! (x$_tapCombo)'
                              : (_tapCombo >= 10
                                  ? 'TỐC ĐỘ CAO! TIẾP TỤC! (x$_tapCombo)'
                                  : 'NHẤP MÀN HÌNH LIÊN TỤC!'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            letterSpacing: 0.3,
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
                            : 'Vuốt hoặc chạm để PHÓNG LƯỚI!',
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
                          // Left: DTU Net Mode badge
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: GameColors.dtuSecondary.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                              boxShadow: GameColors.softShadow(0.08),
                            ),
                            child: const Icon(
                              Icons.radar_rounded,
                              color: GameColors.dtuSecondary,
                              size: 24,
                            ),
                          ),

                          // Center: Bộ phóng Lưới Năng Lượng DTU (100% nguyên bản, không dùng bóng Pokémon)
                          _DtuNetLauncherWidget(
                            isAiming: _dragPos != null,
                            isEpic: _isEpicCo,
                          ),

                          // Right: Số lưới (lượt phóng) còn lại
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _attemptsLeft == 1
                                    ? Colors.red.shade300
                                    : GameColors.dtuSecondary.withValues(alpha: 0.4),
                              ),
                              boxShadow: GameColors.softShadow(0.08),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.grid_4x4_rounded,
                                  size: 14,
                                  color: _attemptsLeft == 1
                                      ? Colors.red.shade600
                                      : GameColors.dtuSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'x$_attemptsLeft',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: _attemptsLeft == 1
                                        ? Colors.red.shade700
                                        : GameColors.text,
                                  ),
                                ),
                              ],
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

/// Bộ phóng Lưới Năng Lượng DTU (nguyên bản thay thế hoàn toàn bóng Pokémon)
class _DtuNetLauncherWidget extends StatelessWidget {
  final bool isAiming;
  final bool isEpic;

  const _DtuNetLauncherWidget({
    required this.isAiming,
    required this.isEpic,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isEpic ? const Color(0xFFF59E0B) : GameColors.dtuSecondary;
    return AnimatedScale(
      scale: isAiming ? 1.08 : 1.0,
      duration: const Duration(milliseconds: 140),
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isEpic
                ? const [Color(0xFF1E293B), Color(0xFF451A03)]
                : const [Color(0xFF0F172A), Color(0xFF1E3A5F)],
          ),
          border: Border.all(color: accent, width: 3.5),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: isAiming ? 0.55 : 0.35),
              blurRadius: isAiming ? 22 : 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: CustomPaint(
          painter: _NetLauncherMeshPainter(accentColor: accent),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: GameColors.primary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: const Text(
                'LƯỚI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NetLauncherMeshPainter extends CustomPainter {
  final Color accentColor;
  const _NetLauncherMeshPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 5;

    // 1. Lưới năng lượng đan chéo bên trong vòng phóng
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: radius)));

    final meshPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.42)
      ..strokeWidth = 1.2;

    const step = 11.0;
    for (double d = -size.width; d <= size.width * 2; d += step) {
      canvas.drawLine(Offset(d, 0), Offset(d - size.height, size.height), meshPaint);
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), meshPaint);
    }
    canvas.restore();

    // 2. Vòng ngắm tâm bên trong
    final innerRing = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, radius * 0.66, innerRing);

    // 3. 4 dấu ngắm (crosshair ticks) ở 4 hướng Đông-Tây-Nam-Bắc
    final tickPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    const tickLen = 7.0;
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy - radius + tickLen), tickPaint);
    canvas.drawLine(Offset(center.dx, center.dy + radius), Offset(center.dx, center.dy + radius - tickLen), tickPaint);
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx - radius + tickLen, center.dy), tickPaint);
    canvas.drawLine(Offset(center.dx + radius, center.dy), Offset(center.dx + radius - tickLen, center.dy), tickPaint);
  }

  @override
  bool shouldRepaint(covariant _NetLauncherMeshPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

