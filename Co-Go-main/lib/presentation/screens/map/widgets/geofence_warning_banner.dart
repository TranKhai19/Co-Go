import 'package:flutter/material.dart';
import '../../../../core/constants/game_colors.dart';

class GeofenceWarningBanner extends StatelessWidget {
  final double distanceMeters;
  final String campusName;
  final VoidCallback? onTeleportToCampus;

  const GeofenceWarningBanner({
    super.key,
    required this.distanceMeters,
    this.campusName = 'cơ sở Hòa Khánh Nam',
    this.onTeleportToCampus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GameColors.warningRed.withOpacity(0.95),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: GameColors.warningRed.withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Colors.white,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Bạn đang ở ngoài $campusName!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Cách khuôn viên: ${distanceMeters.toStringAsFixed(0)}m (Giới hạn: 250m). Các tính năng bắt Cò tạm khóa.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (onTeleportToCampus != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onTeleportToCampus,
              style: TextButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: GameColors.warningRed,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Vào Trường',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
