import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/game_colors.dart';
import '../../logic/providers/location_provider.dart';
import '../../logic/providers/spawn_provider.dart';

class DebugLocationSheet extends ConsumerStatefulWidget {
  const DebugLocationSheet({super.key});

  @override
  ConsumerState<DebugLocationSheet> createState() => _DebugLocationSheetState();
}

class _DebugLocationSheetState extends ConsumerState<DebugLocationSheet> {
  int _selectedCampusIndex = 0;

  static const List<Map<String, dynamic>> quangTrungLocations = [
    {
      'title': 'Cổng chính 03 Quang Trung',
      'subtitle': 'Hải Châu, Đà Nẵng (Tâm cơ sở)',
      'coords': AppConfig.campusQuangTrung,
      'icon': Icons.door_front_door_rounded,
    },
    {
      'title': 'Hội trường lớn A',
      'subtitle': 'Tầng 1 - Khu sự kiện văn nghệ',
      'coords': LatLng(16.07490, 108.22285),
      'icon': Icons.theater_comedy_rounded,
    },
    {
      'title': 'Khu thực hành Tin học B',
      'subtitle': 'Tầng 3 - Phòng máy IT',
      'coords': LatLng(16.07460, 108.22255),
      'icon': Icons.computer_rounded,
    },
    {
      'title': 'Căn tin & Sân thể thao',
      'subtitle': 'Phía sau khu B',
      'coords': LatLng(16.07440, 108.22290),
      'icon': Icons.fastfood_rounded,
    },
    {
      'title': 'Ngoài cơ sở (300m - Test Vi phạm)',
      'subtitle': 'Đường Nguyễn Thị Minh Khai',
      'coords': LatLng(16.07750, 108.22270),
      'icon': Icons.wrong_location_rounded,
    },
  ];

  static const List<Map<String, dynamic>> hoangMinhThaoLocations = [
    {
      'title': 'Cổng chính 120 Hoàng Minh Thảo',
      'subtitle': 'Hòa Khánh Nam (Tâm cơ sở chính)',
      'coords': AppConfig.campusHoangMinhThao,
      'icon': Icons.school_rounded,
    },
    {
      'title': 'Khu hiệu bộ & Giảng đường A',
      'subtitle': 'Tòa nhà trung tâm 120 HMT',
      'coords': LatLng(16.06030, 108.15195),
      'icon': Icons.corporate_fare_rounded,
    },
    {
      'title': 'Thư viện số & Nghiên cứu B',
      'subtitle': 'Tầng 2 Tòa B',
      'coords': LatLng(16.06000, 108.15165),
      'icon': Icons.local_library_rounded,
    },
    {
      'title': 'Căn tin sinh viên HMT',
      'subtitle': 'Khu ẩm thực & nghỉ trưa',
      'coords': LatLng(16.05980, 108.15200),
      'icon': Icons.coffee_rounded,
    },
    {
      'title': 'Ngoài cơ sở (310m - Test Vi phạm)',
      'subtitle': 'Đường Tôn Đức Thắng',
      'coords': LatLng(16.06300, 108.15180),
      'icon': Icons.wrong_location_rounded,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationProvider);
    final locationNotifier = ref.read(locationProvider.notifier);

    final activeLocations = _selectedCampusIndex == 0
        ? quangTrungLocations
        : hoangMinhThaoLocations;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Icon(Icons.tune_rounded,
                      color: GameColors.primary, size: 24),
                  SizedBox(width: 8),
                  Text(
                    'Bộ Giả Lập Vị Trí (Dev/Tester)',
                    style: TextStyle(
                      color: GameColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: GameColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Chọn cơ sở bạn đang đứng để bắt Cò hoặc kiểm tra tính năng GPS:',
            style: TextStyle(color: GameColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),

          // Campus Switcher Tabs
          Container(
            decoration: BoxDecoration(
              color: GameColors.cardMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedCampusIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _selectedCampusIndex == 0
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _selectedCampusIndex == 0
                            ? GameColors.softShadow(0.08)
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          '📍 03 Quang Trung',
                          style: TextStyle(
                            color: _selectedCampusIndex == 0
                                ? GameColors.primary
                                : GameColors.textMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedCampusIndex = 1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _selectedCampusIndex == 1
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _selectedCampusIndex == 1
                            ? GameColors.softShadow(0.08)
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          '📍 120 Hoàng Minh Thảo',
                          style: TextStyle(
                            color: _selectedCampusIndex == 1
                                ? GameColors.primary
                                : GameColors.textMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Tần suất xuất hiện Cò tại cơ sở đang chọn
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: GameColors.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GameColors.primary.withOpacity(0.18)),
            ),
            child: Row(
              children: [
                const Icon(Icons.analytics_rounded, size: 18, color: GameColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _selectedCampusIndex == 0
                        ? 'Tần suất 03 Quang Trung: 55% Thường (55) • 28% Hiếm (28) • 14% Rất hiếm (14) • 3% Sử thi (3)'
                        : 'Tần suất 120 HMT: 55% Thường (55) • 28% Hiếm (28) • 14% Rất hiếm (14) • 3% Sử thi (3)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: GameColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Hotspots List (Scrollable)
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: activeLocations.length,
              itemBuilder: (context, index) {
                final item = activeLocations[index];
                final LatLng coords = item['coords'] as LatLng;
                final isCurrent = locationState.currentPosition.latitude ==
                        coords.latitude &&
                    locationState.currentPosition.longitude == coords.longitude;

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: isCurrent
                        ? const Color(0xFFFFECEE)
                        : GameColors.cardMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isCurrent
                            ? GameColors.primary
                            : Colors.transparent,
                        width: 1.2,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: Icon(
                        item['icon'] as IconData,
                        color: isCurrent ? GameColors.primary : GameColors.textMuted,
                      ),
                      title: Text(
                        item['title'] as String,
                        style: TextStyle(
                          color: GameColors.text,
                          fontSize: 13.5,
                          fontWeight:
                              isCurrent ? FontWeight.bold : FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        item['subtitle'] as String,
                        style: const TextStyle(
                          color: GameColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      trailing: isCurrent
                          ? const Icon(Icons.check_circle_rounded,
                              color: GameColors.primary, size: 20)
                          : const Icon(Icons.chevron_right_rounded,
                              color: GameColors.textHint),
                      onTap: () {
                        locationNotifier.simulateLocation(coords);
                        Navigator.pop(context);
                      },
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),
          // Button Reset toàn bộ Cò
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await ref.read(spawnProvider.notifier).resetAllSpawns();
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✨ Đã hồi sinh và reset lại toàn bộ các con Cò trên bản đồ!'),
                      backgroundColor: GameColors.success,
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text(
                'Hồi Sinh & Reset Toàn Bộ Cò',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: GameColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 8),

          // Action Buttons: Mock Location test & Real GPS resume
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final target = _selectedCampusIndex == 0
                        ? AppConfig.campusQuangTrung
                        : AppConfig.campusHoangMinhThao;
                    locationNotifier.simulateLocation(
                      target,
                      forceMock: true,
                    );
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.bug_report_rounded,
                      color: GameColors.warningRed, size: 18),
                  label: const Text(
                    'Giả Lập Fake GPS',
                    style: TextStyle(
                      color: GameColors.warningRed,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: GameColors.warningRed),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    locationNotifier.resumeRealGps();
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                  label: const Text(
                    'Dùng GPS Thật',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
