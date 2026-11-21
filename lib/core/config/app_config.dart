import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class DtuCampus {
  final String id;
  final String name;
  final String shortName;
  final String address;
  final LatLng center;
  final double radiusMeters;
  final List<LatLng> polygon;

  const DtuCampus({
    required this.id,
    required this.name,
    required this.shortName,
    required this.address,
    required this.center,
    this.radiusMeters = 250.0,
    this.polygon = const [],
  });
}

class AppConfig {
  // DTU Campus 1: Cụm cơ sở 03 & K7/25 Quang Trung (Cùng 1 khuôn viên tại P. Hải Châu 1, Q. Hải Châu, Đà Nẵng)
  static const LatLng campus03QuangTrung = LatLng(16.07478, 108.22285);
  static const LatLng campusK725QuangTrung = LatLng(16.07452, 108.22295);
  // Tâm cơ sở Quang Trung (Khối nhà 03 & hẻm K7/25 ngay bên cạnh)
  static const LatLng campusQuangTrung = LatLng(16.07462, 108.22285);

  // DTU Campus 2: Cơ sở 120 Hoàng Minh Thảo, Hòa Khánh Nam, Liên Chiểu, Đà Nẵng
  // Tọa độ chuẩn theo Google Maps: https://maps.app.goo.gl/rY5BSLjSmfca1WhA6
  static const LatLng campusHoangMinhThao = LatLng(16.04929, 108.16010);

  // ── ĐƯỜNG VIỀN KHUÔN VIÊN (POLYGON GEOFENCE) ───────────────────────────────
  // 1. Đường viền khuôn viên 03 & K7/25 Quang Trung
  static const List<LatLng> campusQuangTrungPolygon = [
    LatLng(16.07490, 108.22260), // Góc Tây Bắc (mặt tiền 03 Quang Trung)
    LatLng(16.07490, 108.22312), // Góc Đông Bắc (cổng Kiệt 7 Quang Trung)
    LatLng(16.07435, 108.22312), // Góc Đông Nam (sau khối K7/25)
    LatLng(16.07435, 108.22260), // Góc Tây Nam (sau thư viện & căn tin)
  ];

  // 2. Đường viền bao quanh toàn bộ khuôn viên Cơ sở 120 Hoàng Minh Thảo (Hòa Khánh Nam)
  // Bao trọn Tòa C, Tòa D, Tòa G, Tòa F, TT Điện Điện Tử, Sân trung tâm theo ảnh vệ tinh & sơ đồ trường
  static const List<LatLng> campusHoangMinhThaoPolygon = [
    LatLng(16.05072, 108.16045), // 1. Góc Đông Bắc: Giao đường Dương Cát Lợi & Hoàng Minh Thảo
    LatLng(16.05000, 108.16065), // 2. Dọc đường HMT: Trước TT Điện Điện Tử & Tòa nhà G
    LatLng(16.04930, 108.16075), // 3. Cổng chính đường Hoàng Minh Thảo (đối diện Yugen Matcha)
    LatLng(16.04875, 108.16065), // 4. Góc Đông Nam: Khúc cua đường Hoàng Minh Thảo
    LatLng(16.04845, 108.15995), // 5. Mặt Nam Tòa nhà D (dọc đường Hoàng Minh Thảo)
    LatLng(16.04820, 108.15890), // 6. Mặt Nam hành lang nội bộ nối sang Tòa C
    LatLng(16.04800, 108.15780), // 7. Góc Tây Nam: Phía sau Tòa nhà C
    LatLng(16.04895, 108.15740), // 8. Góc Tây Bắc Tòa C: Mặt Tây khuôn viên
    LatLng(16.04915, 108.15825), // 9. Ranh giới góc trong giữa Tòa C và Tòa F
    LatLng(16.04985, 108.15805), // 10. Phía Tây Bắc: Khu Duy Tân HKN
    LatLng(16.05025, 108.15875), // 11. Dọc đường Dương Cát Lợi (vòng cung phía Bắc)
    LatLng(16.05060, 108.15950), // 12. Dọc đường Dương Cát Lợi (phía Bắc Tòa nhà F)
  ];

  // Default campus center - Cơ sở 03 & K7/25 Quang Trung
  static const LatLng campusCenter = campusQuangTrung;

  // Camera Bounds around Quang Trung Campus
  static final LatLngBounds quangTrungBounds = LatLngBounds(
    const LatLng(16.07100, 108.21900), // South-West
    const LatLng(16.07800, 108.22650), // North-East
  );

  // Camera Bounds around 120 Hoang Minh Thao Campus
  static final LatLngBounds hoaKhanhNamBounds = LatLngBounds(
    const LatLng(16.04550, 108.15600), // South-West
    const LatLng(16.05300, 108.16400), // North-East
  );

  // Camera Bounds covering both DTU Campuses across Da Nang city
  static final LatLngBounds daNangBounds = LatLngBounds(
    const LatLng(16.03000, 108.12000), // South-West
    const LatLng(16.10000, 108.26000), // North-East
  );

  // Registered DTU Campuses: Đúng 2 cơ sở chính thức của Đại học Duy Tân
  // Dùng ĐƯỜNG VIỀN KHUÔN VIÊN (POLYGON) chính xác, chỉ cần rời khỏi khuôn viên > 5m là bị chặn.
  static List<DtuCampus> campuses = [
    const DtuCampus(
      id: 'quang_trung',
      name: 'Cơ sở 03 & K7/25 Quang Trung',
      shortName: 'Quang Trung',
      address: '03 & K7/25 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
      center: campusQuangTrung,
      radiusMeters: 65.0,
      polygon: campusQuangTrungPolygon,
    ),
    const DtuCampus(
      id: '120_hoang_minh_thao',
      name: 'Cơ sở 120 Hoàng Minh Thảo',
      shortName: 'Hòa Khánh Nam',
      address: '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
      center: campusHoangMinhThao,
      radiusMeters: 80.0,
      polygon: campusHoangMinhThaoPolygon,
    ),
  ];

  /// Cập nhật ranh giới khuôn viên động do Admin vẽ lại
  static void updateCampusPolygon(String campusId, List<LatLng> newPolygon) {
    for (int i = 0; i < campuses.length; i++) {
      if (campuses[i].id == campusId) {
        campuses[i] = DtuCampus(
          id: campuses[i].id,
          name: campuses[i].name,
          shortName: campuses[i].shortName,
          address: campuses[i].address,
          center: campuses[i].center,
          radiusMeters: campuses[i].radiusMeters,
          polygon: List<LatLng>.unmodifiable(newPolygon),
        );
        break;
      }
    }
  }

  // Dung sai GPS tối đa ngoài khuôn viên trường (theo yêu cầu: chỉ cần ra khỏi 5m là chặn)
  static const double maxOutOfCampusToleranceMeters = 5.0;

  // Geofence & Gameplay rules (in meters)
  static const double allowedCampusRadiusMeters = 80.0;
  static const double spawnVisibilityRadiusMeters = 5.0; // Cò chỉ xuất hiện trong bán kính 5m xung quanh người dùng
  static const double maxCatchDistanceMeters = 2.0; // Phạm vi bắt nghiêm ngặt trong bán kính 2.0m (1.5-2m)
  static const double pulseRadarRadiusMeters = 5.0; // Bán kính radar quét xuất hiện 5m xung quanh người dùng

  // Giới hạn bắt & EXP hàng ngày (Theo Balancing Sheet)
  static const int dailyCatchCap = 50; // Tối đa 50 Cò / ngày
  static const int dailyExpCap = 600;  // Tối đa 600 EXP / ngày

  // Supabase Configuration
  // Project Ref: tqbpxbccaelqavkogmzx
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://cotrwmndibqvlbulhtvu.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNvdHJ3bW5kaWJxdmxidWxodHZ1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTMwMDcwOTYsImV4cCI6MjEwODU4MzA5Nn0.ASjDWB67CAA0u1iVt5PMxhL1hs9XouGTJ70eifCTLP0',
  );

  // Map Tile Providers (100% Free, NO API Key required, ultra-fast in Vietnam)
  // 1. Google Maps standard road tiles
  static const String googleMapsTileUrlTemplate =
      'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}';
  static const List<String> googleMapsSubdomains = ['0', '1', '2', '3'];

  // 2. Esri World Street Map (No API Key)
  static const String esriTileUrlTemplate =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';

  // ── BẢN ĐỒ 3D (MapLibre GL + OpenFreeMap) ────────────────────────────────
  // Vector tiles miễn phí, KHÔNG cần API key, có sẵn lớp tòa nhà 3D ("building-3d").
  // Có thể đổi style qua --dart-define=MAP3D_STYLE_URL=... (ví dụ style Mapbox/MapTiler sau này).
  static const String map3DStyleUrl = String.fromEnvironment(
    'MAP3D_STYLE_URL',
    defaultValue: 'https://tiles.openfreemap.org/styles/liberty',
  );
  static const double map3DPitch = 55.0; // Góc nghiêng camera 3D (độ)
  static const double geofenceWallHeightMeters = 4.0; // Chiều cao tường kính ranh giới khuôn viên

  // Active default tile provider
  static const String mapTileUrlTemplate = googleMapsTileUrlTemplate;
  static const List<String> mapSubdomains = googleMapsSubdomains;
  static const String osmTileUrlTemplate = esriTileUrlTemplate;
}
