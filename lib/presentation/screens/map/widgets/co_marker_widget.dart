import 'package:flutter/material.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../data/models/active_spawn.dart';
import '../../../../data/models/co_type.dart';

class CoMarkerWidget extends StatefulWidget {
  final ActiveSpawn spawn;
  final VoidCallback onTap;
  final bool isGodMode;

  const CoMarkerWidget({
    super.key,
    required this.spawn,
    required this.onTap,
    this.isGodMode = false,
  });

  @override
  State<CoMarkerWidget> createState() => _CoMarkerWidgetState();
}

class _CoMarkerWidgetState extends State<CoMarkerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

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
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spawn = widget.spawn;
    final isNearby = spawn.isWithinRadar;
    final rarityColor = GameColors.getRarityColor(spawn.coType?.rarity);
    final distanceText = spawn.distanceToUser != null
        ? GeoUtils.formatDistance(spawn.distanceToUser!)
        : '';

    return GestureDetector(
      onTap: widget.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // If nearby (within 25m), show animated pulsing alert ring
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

              // Main Marker Icon
              Container(
                width: widget.spawn.isEventBoss ? 44 : 38,
                height: widget.spawn.isEventBoss ? 44 : 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: widget.spawn.isEventBoss
                        ? Colors.amber.shade700
                        : (isNearby || widget.isGodMode ? rarityColor : Colors.white),
                    width: widget.spawn.isEventBoss ? 3 : (isNearby ? 2.5 : 2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.spawn.isEventBoss
                          ? Colors.amber.withOpacity(0.8)
                          : (isNearby ? rarityColor.withOpacity(0.5) : Colors.black26),
                      blurRadius: widget.spawn.isEventBoss ? 12 : (isNearby ? 8 : 5),
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    spawn.coType?.spriteAsset ??
                        CoType.spriteAssetFor(spawn.coTypeId),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0.1, -0.85), // focus on the head
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.person_search_rounded,
                      size: 20,
                      color: isNearby ? rarityColor : Colors.grey.shade400,
                    ),
                  ),
                ),
              ),

              // Huy hiệu Vương miện cho Cò Boss Sự Kiện
              if (widget.spawn.isEventBoss)
                Positioned(
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.amber,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 4)],
                    ),
                    child: const Icon(Icons.military_tech_rounded, size: 14, color: Colors.white),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 2),

          // Badge: either "BOSS", "BẮT NGAY", rarity, or distance
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: widget.spawn.isEventBoss
                  ? Colors.amber.shade900
                  : (isNearby ? GameColors.primary : (widget.isGodMode ? rarityColor : Colors.white)),
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 4),
              ],
            ),
            child: Text(
              widget.spawn.isEventBoss
                  ? '👑 BOSS'
                  : (isNearby
                      ? 'BẮT NGAY!'
                      : (widget.isGodMode
                          ? (spawn.coType?.rarity == 'boss' ? 'SỬ THI' : (distanceText.isNotEmpty ? distanceText : 'CÒ DTU'))
                          : distanceText)),
              style: TextStyle(
                color: (isNearby || widget.spawn.isEventBoss || widget.isGodMode) ? Colors.white : GameColors.text,
                fontSize: 9,
                fontWeight: (isNearby || widget.spawn.isEventBoss || widget.isGodMode) ? FontWeight.w900 : FontWeight.w500,
                letterSpacing: (isNearby || widget.spawn.isEventBoss) ? 0.4 : 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
