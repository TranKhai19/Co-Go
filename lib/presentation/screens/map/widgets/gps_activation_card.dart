import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../logic/providers/location_provider.dart';

/// Card/Overlay kích hoạt GPS chuyên nghiệp.
/// Khi người dùng bấm nút, tạo một User Gesture trực tiếp buộc trình duyệt
/// (Safari trên iOS, Chrome trên Android) hoặc hệ điều hành phải nảy popup xin quyền.
class GpsActivationCard extends ConsumerStatefulWidget {
  final bool isCompact;

  const GpsActivationCard({
    super.key,
    this.isCompact = false,
  });

  @override
  ConsumerState<GpsActivationCard> createState() => _GpsActivationCardState();
}

class _GpsActivationCardState extends ConsumerState<GpsActivationCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseScale = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerPermission() {
    ref.read(locationProvider.notifier).requestPermissionAndStart();
  }

  @override
  Widget build(BuildContext context) {
    final locState = ref.watch(locationProvider);
    final isBlocked = locState.isPermissionDeniedForever;
    final isGpsOff = locState.isGpsServiceDisabled;

    if (widget.isCompact) {
      return _buildCompact(locState, isBlocked, isGpsOff);
    }

    return _buildFull(locState, isBlocked, isGpsOff);
  }

  /// Phiên bản nhỏ gọn nằm trong khay "Cò gần đây"
  Widget _buildCompact(LocationState locState, bool isBlocked, bool isGpsOff) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDBA74), width: 1.2),
      ),
      child: Row(
        children: [
          ScaleTransition(
            scale: _pulseScale,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isBlocked ? Colors.red.shade100 : Colors.orange.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isBlocked
                    ? Icons.location_off_rounded
                    : Icons.location_searching_rounded,
                color: isBlocked ? Colors.red.shade700 : Colors.orange.shade800,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isBlocked
                      ? 'Quyền vị trí đang bị chặn'
                      : (isGpsOff
                          ? 'Dịch vụ GPS thiết bị đang tắt'
                          : 'Chưa kích hoạt định vị GPS'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF9A3412),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isBlocked
                      ? 'Bấm nút để xem hướng dẫn mở lại quyền'
                      : 'Cần vị trí để phát hiện Cò trong trường',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFC2410C),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: locState.isLoading ? null : _triggerPermission,
            style: ElevatedButton.styleFrom(
              backgroundColor: isBlocked ? GameColors.warningRed : GameColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: locState.isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    isBlocked
                        ? (kIsWeb ? 'Cách bật' : 'Mở Cài đặt')
                        : 'Bật GPS',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Phiên bản Hộp thoại chi tiết / Banner nổi bật
  Widget _buildFull(LocationState locState, bool isBlocked, bool isGpsOff) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(
          color: isBlocked ? Colors.red.shade300 : const Color(0xFFFFEDD5),
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: _pulseScale,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: isBlocked
                      ? [Colors.red.shade400, Colors.red.shade700]
                      : [const Color(0xFFFF8A00), const Color(0xFFE52E2E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isBlocked ? Colors.red : Colors.orange)
                        .withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                isBlocked
                    ? Icons.location_disabled_rounded
                    : (isGpsOff
                        ? Icons.gps_off_rounded
                        : Icons.location_on_rounded),
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isBlocked
                ? 'Quyền Định Vị Đang Bị Chặn'
                : (isGpsOff
                    ? 'Dịch Vụ Định Vị (GPS) Đang Tắt'
                    : 'Bật Định Vị GPS Để Săn Cò'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: GameColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isBlocked
                ? (kIsWeb
                    ? 'Trình duyệt của bạn đang chặn quyền vị trí cho trang web này. Vui lòng mở lại quyền để tiếp tục chơi.'
                    : 'Bạn đã chặn quyền vị trí của ứng dụng. Vui lòng vào Cài đặt thiết bị để cho phép.')
                : 'Cò Go DTU cần định vị GPS thực tế từ thiết bị để kích hoạt radar và hiển thị các chú Cò quanh khuôn viên trường.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: GameColors.textMuted,
              height: 1.4,
            ),
          ),

          // Hướng dẫn chi tiết từng bước cho Safari / Web nếu bị chặn
          if (isBlocked && kIsWeb) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📌 Hướng dẫn bật lại trên Safari / Chrome:',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '1. Bấm vào biểu tượng "aA" (hoặc ổ khóa) trên thanh địa chỉ trình duyệt.\n2. Chọn "Cài đặt trang web" > Mục "Vị trí" > Chọn "Cho phép" (hoặc "Hỏi").\n3. Bấm nút Thử lại bên dưới để quét Cò.',
                    style: TextStyle(fontSize: 11.5, height: 1.45, color: Color(0xFF475569)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: locState.isLoading
                  ? null
                  : () {
                      if (isBlocked && !kIsWeb) {
                        Geolocator.openAppSettings();
                      } else if (isGpsOff && !kIsWeb) {
                        Geolocator.openLocationSettings();
                      } else {
                        _triggerPermission();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: isBlocked ? Colors.red.shade600 : const Color(0xFFE52E2E),
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: (isBlocked ? Colors.red : const Color(0xFFE52E2E)).withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: locState.isLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Đang kết nối vệ tinh GPS...',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isBlocked
                              ? (kIsWeb ? Icons.refresh_rounded : Icons.settings_rounded)
                              : Icons.my_location_rounded,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isBlocked
                              ? (kIsWeb ? 'Tôi Đã Bật • Thử Lại Ngay' : 'Mở Cài Đặt Thiết Bị')
                              : (isGpsOff ? 'Bật Dịch Vụ GPS' : 'Bật Định Vị & Cho Phép Ngay'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            letterSpacing: 0.2,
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
}

