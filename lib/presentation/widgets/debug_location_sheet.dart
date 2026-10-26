import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/game_colors.dart';
import '../../logic/providers/location_provider.dart';

class DebugLocationSheet extends ConsumerStatefulWidget {
  const DebugLocationSheet({super.key});

  @override
  ConsumerState<DebugLocationSheet> createState() => _DebugLocationSheetState();
}

class _DebugLocationSheetState extends ConsumerState<DebugLocationSheet> {
  int _selectedCampusIndex = 0; // 0: 03 Quang Trung, 1: 120 Hoàng Minh Thảo

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationProvider);
    final locationNotifier = ref.read(locationProvider.notifier);

    final quangTrungLocations = [
      {
        'title': 'Cổng chính 03 Quang Trung',
        'subtitle': 'Gần Cò Tân Sinh Viên (sp-qt-01)',
        'coords': const LatLng(16.074850, 108.222850),
        'icon': Icons.door_front_door_rounded,
      },
      {
        'title': 'Sảnh chính & Thang máy Tòa nhà DTU',
        'subtitle': 'Gần Cò Tân Sinh Viên (sp-qt-02)',
        'coords': const LatLng(16.074750, 108.222650),
        'icon': Icons.apartment_rounded,
      },
      {
        'title': 'Căn-tin & Cà phê sinh viên',
        'subtitle': 'Gần Cò Chạy Điểm (sp-qt-03)',
        'coords': const LatLng(16.074600, 108.222800),
        'icon': Icons.restaurant_rounded,
      },
      {
        'title': 'Thư viện số & Khu tự học',
        'subtitle': 'Gần Cò Chạy Điểm (sp-qt-04)',
        'coords': const LatLng(16.074900, 108.222550),
        'icon': Icons.menu_book_rounded,
      },
      {
        'title': 'Phòng Lab / Hội trường thực hành',
        'subtitle': 'Gần Cò Thi Hộ (sp-qt-05)',
        'coords': const LatLng(16.074650, 108.222500),
        'icon': Icons.computer_rounded,
      },
      {
        'title': 'Sân sảnh trung tâm (Boss Arena)',
        'subtitle': 'Gần Cò Chúa Nợ Môn (Boss sp-qt-07)',
        'coords': const LatLng(16.074720, 108.222720),
        'icon': Icons.military_tech_rounded,
      },
      {
        'title': 'Ngoài khuôn viên Quang Trung (350m)',
        'subtitle': 'Kiểm tra Geofence Warning Banner (>250m)',
        'coords': const LatLng(16.078000, 108.224000),
        'icon': Icons.exit_to_app_rounded,
      },
    ];

    final hoangMinhThaoLocations = [
      {
        'title': 'Cổng chính 120 Hoàng Minh Thảo',
        'subtitle': 'Gần Cò Tân Sinh Viên (sp-01)',
        'coords': const LatLng(16.060210, 108.151740),
        'icon': Icons.door_front_door_rounded,
      },
      {
        'title': 'Nhà xe & Lối vào Căn-tin',
        'subtitle': 'Gần Cò Chạy Điểm (sp-04)',
        'coords': const LatLng(16.059810, 108.151350),
        'icon': Icons.restaurant_rounded,
      },
      {
        'title': 'Giảng đường Khối A & Khối B',
        'subtitle': 'Gần Cò Thi Hộ (sp-06)',
        'coords': const LatLng(16.060750, 108.151620),
        'icon': Icons.school_rounded,
      },
      {
        'title': 'Sân trung tâm (Boss Arena)',
        'subtitle': 'Gần Cò Chúa Nợ Môn (Boss sp-09)',
        'coords': const LatLng(16.060280, 108.151820),
        'icon': Icons.military_tech_rounded,
      },
      {
        'title': 'Ngoài khuôn viên trường (350m)',
        'subtitle': 'Kiểm tra Geofence Warning Banner (>250m)',
        'coords': const LatLng(16.06350, 108.15300),
        'icon': Icons.exit_to_app_rounded,
      },
    ];

    final activeLocations = _selectedCampusIndex == 0
        ? quangTrungLocations
        : hoangMinhThaoLocations;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: const BoxDecoration(
        color: GameColors.surface,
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
                  Icon(Icons.developer_mode_rounded,
                      color: GameColors.dtuSecondary, size: 24),
                  SizedBox(width: 8),
                  Text(
                    'Bộ Giả Lập Vị Trí (Dev/Tester)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white60),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Chọn cơ sở bạn đang đứng để bắt Cò hoặc kiểm tra tính năng GPS:',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
          const SizedBox(height: 12),

          // Campus Switcher Tabs
          Container(
            decoration: BoxDecoration(
              color: GameColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedCampusIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedCampusIndex == 0
                            ? GameColors.dtuPrimary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '📍 03 Quang Trung',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: _selectedCampusIndex == 0
                                ? FontWeight.bold
                                : FontWeight.normal,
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
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedCampusIndex == 1
                            ? GameColors.dtuPrimary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '📍 120 Hoàng Minh Thảo',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: _selectedCampusIndex == 1
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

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
                        ? GameColors.dtuPrimary.withOpacity(0.2)
                        : GameColors.surfaceLight.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isCurrent
                            ? GameColors.dtuPrimary
                            : Colors.transparent,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    leading: Icon(
                      item['icon'] as IconData,
                      color:
                          isCurrent ? GameColors.dtuSecondary : Colors.white70,
                    ),
                    title: Text(
                      item['title'] as String,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight:
                            isCurrent ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      item['subtitle'] as String,
                      style: TextStyle(
                        color: isCurrent ? Colors.white70 : Colors.grey.shade400,
                        fontSize: 11,
                      ),
                    ),
                    trailing: isCurrent
                        ? const Icon(Icons.check_circle_rounded,
                            color: GameColors.dtuSecondary, size: 20)
                        : const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38),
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

          const SizedBox(height: 8),
          const Divider(color: Colors.white12),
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
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: GameColors.warningRed),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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
                    'Dùng GPS Thật (Hiện Tại)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameColors.dtuAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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
