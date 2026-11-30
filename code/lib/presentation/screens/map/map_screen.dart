import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/game_colors.dart';
import '../../../core/services/compass/compass_service.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/models/co_type.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/campus_boundary_provider.dart';
import '../../../logic/providers/happy_hour_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/online_presence_provider.dart';
import '../../../logic/providers/spawn_provider.dart';
import '../../widgets/ui_kit.dart';
import '../catch/catch_launcher.dart';
import '../support/widgets/admin_feedback_management_sheet.dart';
import 'widgets/admin_boundary_drawing_bar.dart';
import 'widgets/admin_live_ops_sheet.dart';
import 'widgets/admin_spawn_control_sheet.dart';
import 'engine/map3d_view.dart';
import 'widgets/broadcast_banner_widget.dart';
import 'widgets/co_marker_widget.dart';
import 'widgets/geofence_warning_banner.dart';
import 'widgets/gps_activation_card.dart';
import 'widgets/mock_location_banner.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _radarPulseController;
  late Animation<double> _radarRadiusAnimation;
  late Animation<double> _radarOpacityAnimation;
  String? _targetedSpawnId;
  bool _isGodMode = true; // Mặc định BẬT Radar Toàn Cảnh cho Admin để thấy toàn bộ Cò ở cả 2 khu vực
  bool _isHeatmapVisible = false;

  // ── Bản đồ 3D ──
  static const _prefKey3D = 'map_3d_enabled';
  final Map3DController _map3d = Map3DController();
  bool _is3D = true; // Mặc định bật 3D
  bool _followUser = true; // Camera bám theo người chơi + xoay theo la bàn
  double? _heading; // Hướng điện thoại đã làm mượt (độ)
  double? _rawHeading;
  DateTime _lastHeadingUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<double>? _compassSub;

  void _startCompass() {
    _compassSub?.cancel();
    _compassSub = compassHeadingStream().listen(_onCompassHeading, onError: (_) {});
  }

  void _onCompassHeading(double h) {
    // Làm mượt theo góc (low-pass trên vòng tròn) để camera không rung
    if (_rawHeading == null) {
      _rawHeading = h;
    } else {
      final diff = ((h - _rawHeading! + 540) % 360) - 180;
      _rawHeading = (_rawHeading! + diff * 0.25 + 360) % 360;
    }
    final now = DateTime.now();
    if (now.difference(_lastHeadingUpdate) < const Duration(milliseconds: 100)) return;
    final prev = _heading;
    final changed = prev == null || (((_rawHeading! - prev + 540) % 360) - 180).abs() >= 2.0;
    if (changed && mounted) {
      _lastHeadingUpdate = now;
      setState(() => _heading = _rawHeading);
    }
  }

  Future<void> _load3DPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey3D);
      if (saved != null && mounted) setState(() => _is3D = saved);
    } catch (_) {}
  }

  Future<void> _toggle3D() async {
    setState(() {
      _is3D = !_is3D;
      _followUser = true;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey3D, _is3D);
    } catch (_) {}
  }

  Future<void> _enableFollowWithCompass() async {
    // Safari iOS chỉ cho đọc la bàn sau khi người dùng chạm cho phép
    final granted = await requestCompassPermission();
    if (granted) _startCompass();
    if (mounted) setState(() => _followUser = true);
  }

  /// Di chuyển camera cho cả 2 engine. Mặc định tắt chế độ bám theo người chơi
  /// (vì đang nhìn tới một vị trí khác), trừ khi [keepFollow] = true.
  void _moveCamera(LatLng target, double zoom, {bool keepFollow = false, bool fly = false}) {
    if (!mounted) return;
    if (_is3D) {
      if (!keepFollow && _followUser) setState(() => _followUser = false);
      _map3d.move(target, zoom, fly: fly);
    } else {
      _mapController.move(target, zoom);
    }
  }

  void _viewCampus(DtuCampus campus) {
    if (!mounted) return;
    _moveCamera(campus.center, 18.0, fly: true);
  }

  @override
  void initState() {
    super.initState();
    _radarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _radarRadiusAnimation = Tween<double>(begin: 0.5, end: AppConfig.spawnVisibilityRadiusMeters).animate(
      CurvedAnimation(parent: _radarPulseController, curve: Curves.easeOutQuad),
    );

    _radarOpacityAnimation = Tween<double>(begin: 0.7, end: 0.0).animate(
      CurvedAnimation(parent: _radarPulseController, curve: Curves.easeOutQuad),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(locationProvider.notifier).resumeLocation();
      }
    });

    _load3DPreference();
    _startCompass();
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    _radarPulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onCoMarkerTapped(ActiveSpawn spawn) {
    final isAdmin = ref.read(authProvider).profile.isAdmin;
    // Trong God Mode, nếu Cò ở xa hơn 5m thì hiển thị bảng điều khiển Cò của Admin
    if (isAdmin && _isGodMode && !spawn.isVisible) {
      _showAdminSpawnDetailSheet(spawn);
      return;
    }
    // Anti-cheat, geofence & radar checks live in catch_launcher.dart
    tryOpenCatch(context, ref, spawn);
  }

  void _showAdminLiveOps(BuildContext context) {
    final locationState = ref.read(locationProvider);
    final activeCampus = locationState.currentCampus ?? AppConfig.campuses[1];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminLiveOpsSheet(
        activeCampusId: activeCampus.id,
        isGodMode: _isGodMode,
        isHeatmapVisible: _isHeatmapVisible,
        onToggleGodMode: (val) {
          setState(() => _isGodMode = val);
        },
        onToggleHeatmap: (val) {
          setState(() => _isHeatmapVisible = val);
        },
      ),
    );
  }

  void _showAdminSpawnDetailSheet(ActiveSpawn spawn) {
    final rarityColor = GameColors.getRarityColor(spawn.coType?.rarity);
    final dist = spawn.distanceToUser != null
        ? GeoUtils.formatDistance(spawn.distanceToUser!)
        : 'Ngoài phạm vi 5m';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: rarityColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: rarityColor, width: 2),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          spawn.coType?.spriteAsset ?? CoType.spriteAssetFor(spawn.coTypeId),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(Icons.pets, color: rarityColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                spawn.coType?.name ?? 'Cò DTU',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              if (spawn.isEventBoss) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade800,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text('BOSS SỰ KIỆN', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ],
                          ),
                          Text(
                            'Độ hiếm: ${spawn.coType?.rarityVi ?? spawn.coTypeId} • Cách Admin: $dist',
                            style: const TextStyle(fontSize: 12, color: GameColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GameColors.cardMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.pin_drop_rounded, size: 16, color: GameColors.primary),
                      const SizedBox(width: 6),
                      Text(
                        'Tọa độ: ${spawn.lat.toStringAsFixed(6)}, ${spawn.lng.toStringAsFixed(6)}',
                        style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                        label: const Text('Thu hồi Cò', style: TextStyle(color: Colors.red, fontSize: 12)),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ref.read(spawnProvider.notifier).adminDeleteSpawn(spawn.id);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Đã thu hồi Cò thành công!')),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.near_me_rounded, size: 18),
                        label: const Text('Dịch chuyển tới đây', style: TextStyle(fontSize: 12)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          ref.read(locationProvider.notifier).adminSimulateLocation(LatLng(spawn.lat, spawn.lng));
                          _moveCamera(LatLng(spawn.lat, spawn.lng), 19.0);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showGodModeMapTapMenu(LatLng point) {
    final locationState = ref.read(locationProvider);
    final activeCampus = locationState.currentCampus ?? AppConfig.campuses[1];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Thao tác Tọa độ (Radar Toàn Cảnh)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Điểm chọn: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(fontSize: 12, color: GameColors.textMuted),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const Icon(Icons.military_tech_rounded, color: Colors.amber),
                  title: const Text('Thả Cò Boss Sử Thi tại điểm này', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Kích hoạt Cò Thi Hộ (Vàng Kim) ngay lập tức', style: TextStyle(fontSize: 11.5)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await ref.read(spawnProvider.notifier).dropEventBoss(
                          campusId: activeCampus.id,
                          targetLocation: point,
                          count: 1,
                          customTitle: 'Cò Boss Sử Thi',
                        );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.amber.shade900,
                          content: Text('Đã thả 1 Cò Boss tại tọa độ đã chọn!'),
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.near_me_rounded, color: Colors.indigo),
                  title: const Text('Dịch chuyển vị trí Admin tới đây', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Mô phỏng vị trí GPS ngay tại điểm vừa chạm', style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(locationProvider.notifier).adminSimulateLocation(point);
                    _moveCamera(point, 18.5);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAdminToolbox(BuildContext context) {
    final locationState = ref.read(locationProvider);
    final activeCampus = locationState.currentCampus ?? AppConfig.campuses[1];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.amber, size: 22),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Công cụ Quản Trị Viên (Admin)',
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Điều khiển ranh giới, spawn Cò và thông số game',
                            style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.dashboard_customize_rounded, color: Colors.indigo),
                  ),
                  title: const Text('Trung Tâm Vận Hành Realtime (LiveOps)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Giám sát CCU, điều khiển Giờ Vàng, thả Boss và phát thông báo', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAdminLiveOps(context);
                  },
                ),
                const Divider(height: 1),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.mark_email_unread_rounded, color: Colors.teal),
                  ),
                  title: const Text('Hộp Thư Phản Hồi Sinh Viên', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Xem danh sách góp ý & trả lời thắc mắc của sinh viên', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (_) => const SizedBox(
                        height: 600,
                        child: AdminFeedbackManagementSheet(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.draw_rounded, color: Colors.amber),
                  ),
                  title: const Text('Tự vẽ biên khu vực bắt Cò (Polygon)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Chạm bản đồ để tự do thêm đỉnh, uốn nắn đường viền trường', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(boundaryProvider.notifier).startDrawing(activeCampus.id);
                  },
                ),
                const Divider(height: 1),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: GameColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.tune_rounded, color: GameColors.primary),
                  ),
                  title: const Text('Giới hạn & Quản lý số lượng Cò', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Chỉnh giới hạn Cò tối đa, rải Cò ngẫu nhiên hoặc dọn sạch Cò', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (_) => AdminSpawnControlSheet(activeCampusId: activeCampus.id),
                    );
                  },
                ),
                const Divider(height: 1),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.location_searching_rounded, color: Colors.blue),
                  ),
                  title: const Text('Mô phỏng vị trí GPS tại cơ sở (Admin Test)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Kiểm tra radar và bắt Cò ngay trong phòng làm việc', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAdminLocationSimulator(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAdminLocationSimulator(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Mô phỏng vị trí GPS (Admin Test)',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Dịch chuyển vị trí đến sân trường để kiểm tra radar và bắt Cò:',
                  style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const Icon(Icons.place_rounded, color: GameColors.primary),
                  title: const Text('Cơ sở 120 Hoàng Minh Thảo', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Sân trung tâm (16.04929, 108.16010)', style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(locationProvider.notifier).adminSimulateCampusLocation('120_hoang_minh_thao');
                    _moveCamera(AppConfig.campusHoangMinhThao, 18.5, keepFollow: true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã dịch chuyển vị trí đến 120 Hoàng Minh Thảo.'),
                        backgroundColor: GameColors.primary,
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.place_rounded, color: Colors.indigo),
                  title: const Text('Cơ sở 03 & K7/25 Quang Trung', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Sảnh chính trường (16.07462, 108.22285)', style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(locationProvider.notifier).adminSimulateCampusLocation('quang_trung');
                    _moveCamera(AppConfig.campusQuangTrung, 18.5, keepFollow: true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã dịch chuyển vị trí đến 03 Quang Trung.'),
                        backgroundColor: GameColors.primary,
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded, color: GameColors.warningRed),
                  title: const Text('Tắt mô phỏng • Quay về GPS thật của thiết bị',
                      style: TextStyle(fontWeight: FontWeight.bold, color: GameColors.warningRed)),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(locationProvider.notifier).refreshLocation();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã quay về GPS thực tế của thiết bị.'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCampusPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Chọn cơ sở DTU',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Di chuyển camera hoặc dịch chuyển vị trí đến cơ sở:',
                  style: TextStyle(color: GameColors.textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                ...AppConfig.campuses.map((c) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: GameColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.school_rounded,
                          color: GameColors.primary),
                    ),
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.address,
                          style: const TextStyle(
                              color: GameColors.textMuted, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Tần suất: 50% Thường • 30% Hiếm • 15% Rất hiếm • 5% Sử thi',
                          style: TextStyle(
                            color: GameColors.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    trailing: SizedBox(
                      height: 34,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _viewCampus(c);
                        },
                        child: const Text('Xem cơ sở',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSpawnFrequencySheet(BuildContext context, DtuCampus? campus) {
    final activeCampus = campus ?? AppConfig.campuses[1]; // default 03 Quang Trung
    final stats = ref.read(spawnProvider.notifier).getSpawnStats(activeCampus.id);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: GameColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.analytics_rounded,
                          color: GameColors.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tần suất xuất hiện Cò DTU',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            activeCampus.name,
                            style: const TextStyle(fontSize: 12, color: GameColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildFrequencyRow(
                  label: 'Cò Trắng / Tân SV (Phổ thông)',
                  count: stats.commonCount,
                  percent: stats.commonPercent,
                  color: GameColors.rarityCommon,
                ),
                const SizedBox(height: 8),
                _buildFrequencyRow(
                  label: 'Cò Xám / Điểm Danh (Hiếm)',
                  count: stats.rareCount,
                  percent: stats.rarePercent,
                  color: GameColors.rarityRare,
                ),
                const SizedBox(height: 8),
                _buildFrequencyRow(
                  label: 'Cò Hồng / Chạy Điểm (Rất hiếm)',
                  count: stats.veryRareCount,
                  percent: stats.veryRarePercent,
                  color: GameColors.rarityVeryRare,
                ),
                const SizedBox(height: 8),
                _buildFrequencyRow(
                  label: 'Cò Vàng Kim / Thi Hộ (Sử thi)',
                  count: stats.bossCount,
                  percent: stats.bossPercent,
                  color: GameColors.rarityBoss,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GameColors.cardMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.radar_rounded, size: 18, color: GameColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cơ chế ẩn: Cò chỉ xuất hiện trong bán kính 5m quanh bạn và chỉ có thể bắt khi tiến lại gần trong bán kính 2m.',
                          style: TextStyle(fontSize: 11.5, color: GameColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFrequencyRow({
    required String label,
    required int count,
    required double percent,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ),
            Text(
              '${percent.toStringAsFixed(0)}% ($count con)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent / 100.0,
            backgroundColor: color.withOpacity(0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 6,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationProvider);
    final spawnState = ref.watch(spawnProvider);
    final boundaryState = ref.watch(boundaryProvider);
    final authProfile = ref.watch(authProvider).profile;
    final presence = ref.watch(onlinePresenceProvider);
    final happyHour = ref.watch(happyHourProvider);
    final isAdmin = authProfile.isAdmin;
    final userPos = locationState.currentPosition;
    final hasFixOrAdmin = locationState.hasRealGpsFix || isAdmin;

    // Phân tách cơ sở rõ ràng: Người chơi ở cơ sở nào thì CHỈ thấy Cò của cơ sở đó
    final currentCampus = locationState.currentCampus ?? AppConfig.campuses.first;
    final isCurrentCampusQt = currentCampus.id == 'quang_trung';
    final campusSpawns = spawnState.spawns.where((s) {
      final isQt = s.lat > 16.07;
      return isCurrentCampusQt ? isQt : !isQt;
    }).toList();

    // Quyền xem toàn bộ Cò CHỈ dành riêng cho Admin đang bật God Mode.
    // Sinh viên (và Admin tắt God Mode) CHỈ nhìn thấy Cò đang hoạt động trong bán kính 5m
    // khi đã có GPS thực tế và đang đứng trong khuôn viên trường.
    final isAdminGodMode = isAdmin && _isGodMode;
    final canSeeLocalSpawns =
        isAdmin || (locationState.hasRealGpsFix && !locationState.isOutOfCampus);
    final visibleSpawns = canSeeLocalSpawns
        ? campusSpawns.where((s) => s.isActive && s.isVisible).toList()
        : <ActiveSpawn>[];
    final mapSpawns = isAdminGodMode
        ? spawnState.spawns.where((s) => s.isActive).toList()
        : visibleSpawns;

    // Danh sách Cò trong khay:
    // - Sinh viên (hoặc Admin tắt God Mode): CHỈ hiển thị các con Cò đã vào bán kính 5m (isVisible)
    // - Admin bật God Mode: Hiển thị các Cò đang hoạt động của cơ sở theo cự ly
    final nearby = (isAdminGodMode
            ? campusSpawns.where((s) => s.isActive).toList()
            : List<ActiveSpawn>.from(visibleSpawns))
      ..sort((a, b) => (a.distanceToUser ?? double.infinity)
          .compareTo(b.distanceToUser ?? double.infinity));

    // Xác định Cò đang được nhắm tới hoặc Cò gần nhất để điều hướng la bàn dẫn đường
    final activeSpawns = isAdminGodMode
        ? campusSpawns.where((s) => s.isActive).toList()
        : visibleSpawns;
    ActiveSpawn? activeTarget;
    if (_targetedSpawnId != null) {
      activeTarget = activeSpawns.where((s) => s.id == _targetedSpawnId).firstOrNull;
    }
    activeTarget ??= (List<ActiveSpawn>.from(activeSpawns)
      ..sort((a, b) => (a.distanceToUser ?? double.infinity)
          .compareTo(b.distanceToUser ?? double.infinity)))
        .firstOrNull;

    final distToTarget = (activeTarget != null && hasFixOrAdmin)
        ? GeoUtils.distanceMeters(userPos, activeTarget.coordinates)
        : double.infinity;
    final isTargetCatchable = distToTarget <= AppConfig.maxCatchDistanceMeters;

    // Tự động căn chỉnh camera theo GPS thực tế của điện thoại khi có tín hiệu fix đầu tiên hoặc vị trí thay đổi
    ref.listen<LocationState>(locationProvider, (previous, next) {
      if (next.hasRealGpsFix) {
        if (previous == null ||
            !previous.hasRealGpsFix ||
            previous.currentPosition != next.currentPosition) {
          // 3D: Map3DView tự bám theo khi _followUser = true. 2D: dời camera như cũ.
          if (!_is3D) {
            _mapController.move(next.currentPosition, _mapController.camera.zoom);
          }
        }
      }
      if (next.hasRealGpsFix || isAdmin) {
        ref.read(onlinePresenceProvider.notifier).updateLocation(
          next.currentPosition.latitude,
          next.currentPosition.longitude,
          next.currentCampus?.id ?? (next.currentPosition.latitude > 16.07 ? 'quang_trung' : '120_hoang_minh_thao'),
        );
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          // 1a. Bản đồ 3D (MapLibre GL + OpenFreeMap): tòa nhà 3D, camera nghiêng, xoay theo la bàn
          if (_is3D)
            Map3DView(
              controller: _map3d,
              initialCenter: userPos,
              initialZoom: 18.0,
              userPos: userPos,
              showUser: locationState.hasRealGpsFix || isAdmin,
              showRadar: locationState.hasRealGpsFix,
              heading: _heading,
              followUser: _followUser,
              godMode: isAdminGodMode,
              spawns: mapSpawns,
              campuses: AppConfig.campuses.map((campus) {
                final dynamicPoly = boundaryState.campusBoundaries[campus.id] ?? campus.polygon;
                final isEditingThis =
                    boundaryState.isDrawingMode && boundaryState.activeCampusId == campus.id;
                return Map3DCampusShape(
                  id: campus.id,
                  editing: isEditingThis,
                  points: isEditingThis && boundaryState.editingPoints.isNotEmpty
                      ? boundaryState.editingPoints
                      : dynamicPoly,
                );
              }).toList(),
              editingVertices:
                  boundaryState.isDrawingMode ? boundaryState.editingPoints : const [],
              heatmapPoints: (isAdmin && _isHeatmapVisible)
                  ? presence.onlinePlayers
                      .where((p) => isCurrentCampusQt ? p.lat > 16.07 : p.lat < 16.07)
                      .map((p) => LatLng(p.lat, p.lng))
                      .toList()
                  : const [],
              routeLine: (hasFixOrAdmin &&
                      activeTarget != null &&
                      (isAdmin || distToTarget <= 60.0))
                  ? [userPos, activeTarget.coordinates]
                  : null,
              routeCatchable: isTargetCatchable,
              onMapTap: (point) {
                if (ref.read(boundaryProvider).isDrawingMode) {
                  ref.read(boundaryProvider.notifier).addPoint(point);
                } else if (isAdmin && _isGodMode) {
                  _showGodModeMapTapMenu(point);
                }
              },
              onSpawnTap: _onCoMarkerTapped,
              onVertexTap: (i) => ref.read(boundaryProvider.notifier).removePoint(i),
              onUserGesture: () {
                if (_followUser) setState(() => _followUser = false);
              },
            )
          else
          // 1b. FlutterMap 2D: Tự do bám theo GPS thực tế của người dùng ở bất cứ đâu (Không lock bounds)
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: userPos,
              initialZoom: 18.0,
              minZoom: 4.0,
              maxZoom: 19.5,
              onTap: (tapPosition, point) {
                if (ref.read(boundaryProvider).isDrawingMode) {
                  ref.read(boundaryProvider.notifier).addPoint(point);
                } else if (isAdmin && _isGodMode) {
                  _showGodModeMapTapMenu(point);
                }
              },
            ),
            children: [
              // Tile Layer (Google Maps with Esri fallback - ZERO API KEY REQUIRED)
              TileLayer(
                urlTemplate: AppConfig.mapTileUrlTemplate,
                fallbackUrl: AppConfig.esriTileUrlTemplate,
                subdomains: AppConfig.mapSubdomains,
                userAgentPackageName: 'com.dtu.co_dtu',
                maxNativeZoom: 19,
                maxZoom: 20.0,
              ),

              // 2. Geofence Polygons: Đường viền bao quanh toàn bộ khuôn viên trường (Động theo Admin)
              PolygonLayer(
                polygons: AppConfig.campuses.map((campus) {
                  final dynamicPoly = boundaryState.campusBoundaries[campus.id] ?? campus.polygon;
                  final isEditingThis = boundaryState.isDrawingMode && boundaryState.activeCampusId == campus.id;
                  final points = isEditingThis && boundaryState.editingPoints.isNotEmpty
                      ? boundaryState.editingPoints
                      : dynamicPoly;

                  return Polygon(
                    points: points,
                    color: isEditingThis
                        ? Colors.amber.withOpacity(0.18)
                        : GameColors.primary.withOpacity(0.08),
                    borderColor: isEditingThis
                        ? Colors.amber.shade800
                        : GameColors.primary.withOpacity(0.85),
                    borderStrokeWidth: isEditingThis ? 3.5 : 2.5,
                    isFilled: true,
                  );
                }).toList(),
              ),

              // 2.1 Player Heatmap Layer (Bản đồ nhiệt Người chơi online cho Admin)
              if (isAdmin && _isHeatmapVisible)
                CircleLayer(
                  circles: presence.onlinePlayers
                      .where((p) => isCurrentCampusQt ? p.lat > 16.07 : p.lat < 16.07)
                      .expand((p) => [
                            // Vòng nhiệt tản ngoài cùng (35m)
                            CircleMarker(
                              point: LatLng(p.lat, p.lng),
                              radius: 35.0,
                              useRadiusInMeter: true,
                              color: Colors.amber.withOpacity(0.12),
                              borderStrokeWidth: 0,
                            ),
                            // Vòng nhiệt trung gian (20m)
                            CircleMarker(
                              point: LatLng(p.lat, p.lng),
                              radius: 20.0,
                              useRadiusInMeter: true,
                              color: Colors.orange.withOpacity(0.25),
                              borderStrokeWidth: 0,
                            ),
                            // Vòng tâm nhiệt tập trung (8m)
                            CircleMarker(
                              point: LatLng(p.lat, p.lng),
                              radius: 8.0,
                              useRadiusInMeter: true,
                              color: Colors.redAccent.withOpacity(0.45),
                              borderColor: Colors.red.withOpacity(0.7),
                              borderStrokeWidth: 1.2,
                            ),
                          ])
                      .toList(),
                ),

              // 3. Dynamic Animated Radar Pulse Circles around User (Chỉ hiển thị khi có GPS thực tế)
              if (locationState.hasRealGpsFix)
                AnimatedBuilder(
                  animation: _radarPulseController,
                  builder: (context, child) {
                    return CircleLayer(
                      circles: [
                        // Expanding radar wave up to 5m visibility zone
                        CircleMarker(
                          point: userPos,
                          radius: _radarRadiusAnimation.value,
                          useRadiusInMeter: true,
                          color: GameColors.radarPulse
                              .withOpacity(_radarOpacityAnimation.value * 0.25),
                          borderColor: GameColors.radarPulse
                              .withOpacity(_radarOpacityAnimation.value),
                          borderStrokeWidth: 1.5,
                        ),
                        // Solid 5m detection boundary (where Cò appear)
                        CircleMarker(
                          point: userPos,
                          radius: AppConfig.spawnVisibilityRadiusMeters,
                          useRadiusInMeter: true,
                          color: GameColors.radarPulse.withOpacity(0.04),
                          borderColor: GameColors.radarPulse.withOpacity(0.4),
                          borderStrokeWidth: 1.2,
                        ),
                        // Inner 1m catch boundary (where Cò can be caught)
                        CircleMarker(
                          point: userPos,
                          radius: AppConfig.maxCatchDistanceMeters,
                          useRadiusInMeter: true,
                          color: GameColors.primary.withOpacity(0.12),
                          borderColor: GameColors.primary.withOpacity(0.85),
                          borderStrokeWidth: 1.8,
                        ),
                      ],
                    );
                  },
                ),

              // 3.1 Đường laser chỉ hướng trực tiếp từ người chơi đến Cò mục tiêu (Navigation Guideline)
              if (hasFixOrAdmin && activeTarget != null && (isAdmin || distToTarget <= 60.0))
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [userPos, activeTarget.coordinates],
                      strokeWidth: 2.8,
                      color: isTargetCatchable
                          ? Colors.green.withValues(alpha: 0.85)
                          : GameColors.primary.withValues(alpha: 0.75),
                      borderStrokeWidth: 1.2,
                      borderColor: Colors.white,
                    ),
                  ],
                ),

              // 4. Spawns Markers Layer
              MarkerLayer(
                markers: [
                  // User Avatar Marker - Luôn hiển thị cho Admin, hoặc khi sinh viên có GPS thật
                  if (locationState.hasRealGpsFix || isAdmin)
                    Marker(
                      point: userPos,
                      width: 50,
                      height: 50,
                      child: _buildUserAvatarMarker(),
                    ),

                  // Cò Active Spawns Markers:
                  // - Admin ở chế độ Radar Toàn Cảnh (God Mode): Hiển thị TOÀN BỘ CÒ Ở CẢ 2 KHU VỰC (03 Quang Trung VÀ 120 Hoàng Minh Thảo)!
                  // - Sinh viên (hoặc Admin chuyển sang góc nhìn sinh viên 5m): CHỈ hiển thị Cò cơ sở hiện tại trong bán kính 5m (isVisible)
                  ...mapSpawns
                      .map((spawn) {
                        return Marker(
                          point: spawn.coordinates,
                          width: 72,
                          height: 76,
                          child: CoMarkerWidget(
                            spawn: spawn,
                            isGodMode: isAdminGodMode,
                            onTap: () => _onCoMarkerTapped(spawn),
                          ),
                        );
                      }),

                  // Các điểm đỉnh khi Admin đang tự vẽ ranh giới (Polygon Vertices)
                  if (boundaryState.isDrawingMode)
                    ...List.generate(boundaryState.editingPoints.length, (i) {
                      final pt = boundaryState.editingPoints[i];
                      return Marker(
                        point: pt,
                        width: 30,
                        height: 30,
                        child: GestureDetector(
                          onTap: () => ref.read(boundaryProvider.notifier).removePoint(i),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.amber.shade900,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ],
          ),

          // 5. Top Status Overlay & Warning Banners
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (boundaryState.isDrawingMode)
                  const AdminBoundaryDrawingBar()
                else ...[
                  _buildTopBar(
                    locationState.currentCampus,
                    !isAdmin && locationState.isOutOfCampus,
                  ),

                  // Thông báo Khẩn cấp Toàn trường (Broadcast In-Game Banner)
                  const BroadcastBannerWidget(),

                  // Chỉ báo Giờ Vàng (Rush Hour / Happy Hour)
                  if (happyHour.isHappyHour)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFB78103), Color(0xFFF59E0B), Color(0xFFD97706)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(color: Colors.amber.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_rounded, color: Colors.white, size: 19),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '⚡ GIỜ VÀNG SĂN CÒ SỬ THI (${happyHour.timeRemainingText})',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'TỶ LỆ CAO',
                              style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Thanh Điều khiển Nhanh cho Admin (God Mode / Heatmap / LiveOps)
                  if (isAdmin)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                      child: Row(
                        children: [
                          // Toggle God Mode (Radar Toàn Cảnh)
                          InkWell(
                            onTap: () => setState(() => _isGodMode = !_isGodMode),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _isGodMode ? Colors.purple.shade700 : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: GameColors.softShadow(0.08),
                                border: Border.all(
                                  color: _isGodMode ? Colors.purple.shade700 : Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isGodMode ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                    size: 13,
                                    color: _isGodMode ? Colors.white : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _isGodMode ? 'Radar: Toàn cảnh' : 'Radar: 5m',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: _isGodMode ? Colors.white : Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Toggle Heatmap (Bản đồ nhiệt Người chơi)
                          InkWell(
                            onTap: () => setState(() => _isHeatmapVisible = !_isHeatmapVisible),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _isHeatmapVisible ? Colors.orange.shade800 : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: GameColors.softShadow(0.08),
                                border: Border.all(
                                  color: _isHeatmapVisible ? Colors.orange.shade800 : Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isHeatmapVisible ? Icons.local_fire_department_rounded : Icons.whatshot_outlined,
                                    size: 13,
                                    color: _isHeatmapVisible ? Colors.white : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _isHeatmapVisible ? 'Nhiệt: Bật' : 'Nhiệt: Tắt',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: _isHeatmapVisible ? Colors.white : Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          // LiveOps Hub Pill
                          InkWell(
                            onTap: () => _showAdminLiveOps(context),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.indigo.shade700,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: GameColors.softShadow(0.08),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.dashboard_customize_rounded, size: 13, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    'LiveOps (${presence.count})',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // La bàn dẫn đường & Điều hướng phương vị 360° (Navigation Direction HUD)
                  if (hasFixOrAdmin &&
                      activeTarget != null &&
                      (isAdmin || distToTarget < 120.0))
                    _buildNavigationHUD(
                      userPos: userPos,
                      target: activeTarget,
                      dist: distToTarget,
                      isCatchable: isTargetCatchable,
                    ),
                ],

                // 1. Thông báo trạng thái GPS nếu đang chờ, chưa có GPS thực tế hoặc bị lỗi quyền (Chỉ hiển thị cho Sinh viên, Admin được miễn trừ)
                if (!isAdmin && !locationState.hasRealGpsFix)
                  locationState.isPermissionDeniedForever
                      ? const GpsActivationCard(isCompact: false)
                      : Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: (locationState.errorMessage != null
                                    ? GameColors.warningRed
                                    : GameColors.warning)
                                .withOpacity(0.95),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                locationState.isLoading
                                    ? Icons.sync_rounded
                                    : Icons.location_searching_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  locationState.errorMessage ??
                                      (locationState.isLoading
                                          ? (kIsWeb
                                              ? 'Đang xác định GPS... Vui lòng bấm "Cho phép" khi trình duyệt hỏi vị trí.'
                                              : 'Đang tìm kiếm tín hiệu GPS... Vui lòng chờ thiết bị khóa tọa độ.')
                                          : 'Chưa nhận được GPS. Bấm "Bật ngay" để cấp quyền vị trí.'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (locationState.isGpsServiceDisabled && !kIsWeb)
                                TextButton(
                                  onPressed: () => Geolocator.openLocationSettings(),
                                  child: const Text('Bật GPS',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold)),
                                )
                              else
                                ElevatedButton(
                                  onPressed: () => ref
                                      .read(locationProvider.notifier)
                                      .requestPermissionAndStart(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: GameColors.primary,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    elevation: 1,
                                  ),
                                  child: const Text('Bật ngay',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                ),
                            ],
                          ),
                        )
                // Thông báo khi Admin đang bật chế độ mô phỏng vị trí
                else if (locationState.isSimulatedByAdmin)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade700,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: GameColors.softShadow(0.12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_searching_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Admin Test: Đang mô phỏng vị trí tại ${locationState.currentCampus?.name}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.read(locationProvider.notifier).refreshLocation(),
                          child: const Text(
                            'Về GPS thật',
                            style: TextStyle(
                              color: Colors.amberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                // 2. Geofence Out-of-Campus Banner khi đã có GPS thật nhưng ở ngoài trường (Chỉ hiển thị cho Sinh viên)
                else if (!isAdmin && locationState.isOutOfCampus)
                  GeofenceWarningBanner(
                    distanceMeters: locationState.distanceToCampusCenter,
                    campusName: locationState.currentCampus?.name ?? 'cơ sở DTU',
                  ),

                // Mock Location Anti-cheat Banner (Chỉ kiểm tra Sinh viên)
                if (!isAdmin && locationState.isMockLocation)
                  const MockLocationBanner(),
              ],
            ),
          ),

          // 6. Bottom: floating controls + "Cò gần đây" panel
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 16, bottom: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Nút công cụ Quản Trị Viên (Admin)
                      if (isAdmin) ...[
                        CircleIconButton(
                          icon: Icons.dashboard_customize_rounded,
                          color: Colors.indigo,
                          tooltip: 'Trung tâm Vận hành LiveOps',
                          onTap: () => _showAdminLiveOps(context),
                        ),
                        const SizedBox(height: 10),
                        CircleIconButton(
                          icon: Icons.admin_panel_settings_rounded,
                          color: Colors.amber.shade800,
                          tooltip: 'Công cụ Admin DTU',
                          onTap: () => _showAdminToolbox(context),
                        ),
                        const SizedBox(height: 10),
                      ],
                      // Chuyển đổi bản đồ 2D ↔ 3D
                      CircleIconButton(
                        icon: _is3D ? Icons.map_rounded : Icons.view_in_ar_rounded,
                        color: Colors.teal.shade600,
                        tooltip: _is3D ? 'Chuyển sang bản đồ 2D' : 'Chuyển sang bản đồ 3D',
                        onTap: _toggle3D,
                      ),
                      const SizedBox(height: 10),
                      // La bàn: bật = camera xoay theo hướng điện thoại; bấm lần nữa = quay về hướng Bắc
                      if (_is3D) ...[
                        CircleIconButton(
                          icon: _followUser && _heading != null
                              ? Icons.explore_rounded
                              : Icons.explore_outlined,
                          color: _followUser ? GameColors.info : GameColors.textMuted,
                          tooltip: _followUser
                              ? 'Đang xoay theo hướng điện thoại (bấm để về hướng Bắc)'
                              : 'Xoay bản đồ theo hướng điện thoại',
                          onTap: () {
                            if (_followUser) {
                              setState(() => _followUser = false);
                              _map3d.resetNorth();
                            } else {
                              _moveCamera(userPos, _map3d.zoom, keepFollow: true);
                              _enableFollowWithCompass();
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      CircleIconButton(
                        icon: locationState.isLoading
                            ? Icons.sync_rounded
                            : Icons.my_location_rounded,
                        color: hasFixOrAdmin
                            ? GameColors.primary
                            : GameColors.warning,
                        tooltip: 'Định vị của bạn',
                        onTap: () {
                          ref.read(locationProvider.notifier).refreshLocation();
                          _moveCamera(userPos, 18.0, keepFollow: true);
                          if (_is3D) _enableFollowWithCompass();
                        },
                      ),
                    ],
                  ),
                ),
                _buildNearbyPanel(nearby),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(DtuCampus? campus, bool isOutOfCampus) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _showCampusPicker(context),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isOutOfCampus
                        ? GameColors.warningRed.withOpacity(0.5)
                        : Colors.transparent,
                  ),
                  boxShadow: GameColors.softShadow(0.12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      color: isOutOfCampus
                          ? GameColors.warningRed
                          : GameColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        campus != null
                            ? 'Khuôn viên DTU • ${campus.shortName}'
                            : 'Khuôn viên DTU',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: GameColors.text,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        color: GameColors.textMuted, size: 20),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleIconButton(
            icon: Icons.swap_horiz_rounded,
            size: 48,
            tooltip: 'Đổi cơ sở DTU',
            onTap: () => _showCampusPicker(context),
          ),
        ],
      ),
    );
  }

  Widget _buildNearbyPanel(List<ActiveSpawn> nearby) {
    final isAdmin = ref.watch(authProvider).profile.isAdmin;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: GameColors.softShadow(0.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Cò gần đây',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
              ),
              InkWell(
                onTap: () {
                  final campus = ref.read(locationProvider).currentCampus;
                  _showSpawnFrequencySheet(context, campus);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: GameColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.analytics_outlined, size: 13, color: GameColors.primary),
                      SizedBox(width: 4),
                      Text(
                        'Tần suất: 50/30/15/5%',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: GameColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: (!isAdmin && !ref.watch(locationProvider).hasRealGpsFix) ? 76 : 92,
            child: (!isAdmin && !ref.watch(locationProvider).hasRealGpsFix)
                ? const GpsActivationCard(isCompact: true)
                : nearby.isEmpty
                    ? Center(
                        child: Text(
                          (!isAdmin && ref.watch(locationProvider).isOutOfCampus)
                              ? 'Bạn đang ở ngoài khuôn viên trường.\nHãy di chuyển vào trong trường để bắt Cò!'
                              : (isAdmin
                                  ? 'Chưa có Cò nào trên bản đồ.\nHãy bấm menu Admin để sinh Cò ngay!'
                                  : 'Chưa có Cò nào xuất hiện trong bán kính 5m.\nHãy đi lại gần các khu vực trong trường!'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: GameColors.textMuted, fontSize: 12),
                        ),
                      )
                    : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: nearby.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final s = nearby[i];
                      final isCurrentTarget = _targetedSpawnId == s.id;
                      final locState = ref.read(locationProvider);
                      final bearing = (locState.hasRealGpsFix || isAdmin)
                          ? GeoUtils.calculateBearing(locState.currentPosition, s.coordinates)
                          : 0.0;
                      final dirShort = GeoUtils.getShortCardinalDirection(bearing);
                      final dirArrow = GeoUtils.getDirectionArrow(bearing);

                      return GestureDetector(
                        onTap: () {
                          setState(() => _targetedSpawnId = s.id);
                          _moveCamera(s.coordinates, 18.5);
                          if (s.isVisible) _onCoMarkerTapped(s);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 78,
                          decoration: BoxDecoration(
                            color: isCurrentTarget
                                ? GameColors.primary.withValues(alpha: 0.08)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCurrentTarget
                                  ? GameColors.primary
                                  : Colors.transparent,
                              width: 1.8,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CoSpriteTile(
                                asset: s.coType?.spriteAsset ??
                                    CoType.spriteAssetFor(s.coTypeId),
                                rarity: s.coType?.rarity,
                                size: 54,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    dirArrow,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: s.isWithinRadar
                                          ? GameColors.primary
                                          : GameColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 1),
                                  Text(
                                    dirShort,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: s.isWithinRadar
                                          ? GameColors.primary
                                          : GameColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    s.distanceToUser != null
                                        ? GeoUtils.formatDistance(s.distanceToUser!)
                                        : '--',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: s.isWithinRadar
                                          ? GameColors.primary
                                          : GameColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// La bàn dẫn đường trực quan xoay 360 độ theo góc phương vị tới Cò
  Widget _buildNavigationHUD({
    required LatLng userPos,
    required ActiveSpawn target,
    required double dist,
    required bool isCatchable,
  }) {
    final bearing = GeoUtils.calculateBearing(userPos, target.coordinates);
    final dirName = GeoUtils.getCardinalDirection(bearing);
    final dirArrow = GeoUtils.getDirectionArrow(bearing);
    final isVisible = dist <= AppConfig.spawnVisibilityRadiusMeters;

    final rarityColor = target.coType?.rarity == 'boss'
        ? Colors.amber.shade800
        : target.coType?.rarity == 'very_rare'
            ? Colors.purple.shade700
            : target.coType?.rarity == 'rare'
                ? Colors.blue.shade700
                : GameColors.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: GestureDetector(
        onTap: () {
          _moveCamera(target.coordinates, 18.5);
          if (isCatchable) {
            _onCoMarkerTapped(target);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCatchable
                  ? Colors.green.shade600
                  : (isVisible ? GameColors.primary : GameColors.border),
              width: isCatchable ? 2.0 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: (isCatchable ? Colors.green : GameColors.primary)
                    .withValues(alpha: 0.16),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              // Mũi tên la bàn xoay 360 độ chỉ thẳng hướng chú Cò
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isCatchable ? Colors.green : GameColors.primary)
                      .withValues(alpha: 0.12),
                  border: Border.all(
                    color: isCatchable ? Colors.green.shade600 : GameColors.primary,
                    width: 1.6,
                  ),
                ),
                child: Center(
                  child: Transform.rotate(
                    angle: (bearing * math.pi / 180.0),
                    child: Icon(
                      Icons.navigation_rounded,
                      color: isCatchable ? Colors.green.shade700 : GameColors.primary,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Tên Cò, Phẩm cấp, Khoảng cách và Hướng địa lý
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            target.coType?.name ?? 'Bé Cò DTU',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: rarityColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: (isCatchable ? Colors.green : Colors.blue.shade700)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isCatchable
                                ? '⚡ Bắt ngay!'
                                : (isVisible ? '👀 Đã thấy' : '🧭 Dò hướng'),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: isCatchable ? Colors.green.shade800 : Colors.blue.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.place_rounded,
                          size: 13,
                          color: isCatchable ? Colors.green.shade700 : GameColors.textMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          GeoUtils.formatDistance(dist),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isCatchable ? Colors.green.shade700 : GameColors.text,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• Hướng $dirName ($dirArrow ${bearing.toStringAsFixed(0)}°)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: GameColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Thumbnail sprite của chú Cò đang nhắm đến
              CoSpriteTile(
                asset: target.coType?.spriteAsset ?? CoType.spriteAssetFor(target.coTypeId),
                rarity: target.coType?.rarity,
                size: 34,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserAvatarMarker() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GameColors.radarPulse.withOpacity(0.25),
          ),
        ),
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFE6E8),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const ClipOval(
            child: AppMascot(
              fit: BoxFit.cover,
              alignment: Alignment(0, -0.85),
            ),
          ),
        ),
      ],
    );
  }
}
