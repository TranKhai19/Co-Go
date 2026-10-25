import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Thư viện hỗ trợ hiệu ứng rung (HapticFeedback)
import '../../../../core/constants/game_colors.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../data/models/active_spawn.dart';

class CoMarkerWidget extends StatefulWidget {
  final ActiveSpawn spawn;
  final VoidCallback onTap;

  const CoMarkerWidget({
    super.key,
    required this.spawn,
    required this.onTap,
  });

  @override
  State<CoMarkerWidget> createState() => _CoMarkerWidgetState();
}

class _CoMarkerWidgetState extends State<CoMarkerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _previousInRange = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _previousInRange = widget.spawn.isWithinRadar;
  }

  @override
  void didUpdateWidget(covariant CoMarkerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isNearby = widget.spawn.isWithinRadar;

    // Khi người chơi vừa bước vào bán kính <= 25m: kích hoạt hiệu ứng rung
    if (isNearby && !_previousInRange) {
      HapticFeedback.heavyImpact();
    }
    _previousInRange = isNearby;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spawn = widget.spawn;
    final isNearby = spawn.isWithinRadar; // True nếu <= 25m, False nếu > 25m
    final rarityColor = GameColors.getRarityColor(spawn.coType?.rarity);
    final distanceText = spawn.distanceToUser != null
        ? GeoUtils.formatDistance(spawn.distanceToUser!)
        : '';

    return Opacity(
      // > 25m: Hiển thị mờ (opacity 0.45); <= 25m: Hiển thị rõ nét (opacity 1.0)
      opacity: isNearby ? 1.0 : 0.45,
      child: GestureDetector(
        // <= 25m: Mở khóa thao tác chạm (onTap); > 25m: Khóa bấm
        onTap: isNearby
            ? widget.onTap
            : () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Cò đang ở quá xa ($distanceText)! Hãy di chuyển lại gần dưới 25m để bắt.',
                    ),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hiệu ứng vòng tròn xung quanh Marker
            Stack(
              alignment: Alignment.center,
              children: [
                if (isNearby)
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: rarityColor.withOpacity(0.35),
                            border: Border.all(
                              color: rarityColor,
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                // Icon chính của Cò
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isNearby
                        ? GameColors.surface
                        : GameColors.surface.withOpacity(0.8),
                    border: Border.all(
                      color: isNearby ? rarityColor : Colors.grey.shade600,
                      width: isNearby ? 2.5 : 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isNearby
                            ? rarityColor.withOpacity(0.6)
                            : Colors.black38,
                        blurRadius: isNearby ? 8 : 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    _getIconForCo(spawn.coTypeId),
                    size: 20,
                    color: isNearby ? rarityColor : Colors.grey.shade400,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 2),

            // Nhãn hiển thị trạng thái hoặc khoảng cách
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isNearby ? rarityColor : Colors.black87,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4),
                ],
              ),
              child: Text(
                isNearby ? 'BẮT NGAY!' : distanceText,
                style: TextStyle(
                  color: isNearby ? Colors.white : Colors.white70,
                  fontSize: 9,
                  fontWeight: isNearby ? FontWeight.w900 : FontWeight.w500,
                  letterSpacing: isNearby ? 0.4 : 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForCo(String coTypeId) {
    switch (coTypeId) {
      case 'co_chua_hoc_lai':
        return Icons.local_fire_department_rounded;
      case 'co_thi_ho':
        return Icons.visibility_off_rounded;
      case 'co_chay_diem':
        return Icons.attach_money_rounded;
      case 'co_tan_sinh_vien':
      default:
        return Icons.person_search_rounded;
    }
  }
}