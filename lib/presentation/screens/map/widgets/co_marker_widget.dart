import 'package:flutter/material.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../data/models/active_spawn.dart';
import '../../../../data/models/co_type.dart';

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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isNearby ? GameColors.surface : GameColors.surface.withOpacity(0.8),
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
                child: ClipOval(
                  child: ColorFiltered(
                    // Grey out Cò that are still out of radar range
                    colorFilter: isNearby
                        ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                        : const ColorFilter.matrix(<double>[
                            0.33, 0.33, 0.33, 0, 0, //
                            0.33, 0.33, 0.33, 0, 0, //
                            0.33, 0.33, 0.33, 0, 0, //
                            0, 0, 0, 0.85, 0,
                          ]),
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
              ),
            ],
          ),

          const SizedBox(height: 2),

          // Badge: either "BẮT NGAY" or distance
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
    );
  }
}
