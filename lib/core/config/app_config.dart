import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class DtuCampus {
  final String id;
  final String name;
  final String shortName;
  final String address;
  final LatLng center;
  final double radiusMeters;

  const DtuCampus({
    required this.id,
    required this.name,
    required this.shortName,
    required this.address,
    required this.center,
    this.radiusMeters = 250.0,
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
  // Bán kính được tinh chỉnh gọn gàng, vừa khít khuôn viên trường để kiểm soát chính xác sinh viên có ở trong trường hay không.
  static const List<DtuCampus> campuses = [
    DtuCampus(
      id: 'quang_trung',
      name: 'Cơ sở 03 & K7/25 Quang Trung',
      shortName: 'Quang Trung',
      address: '03 & K7/25 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
      center: campusQuangTrung,
      radiusMeters: 65.0, // Vừa vặn khuôn viên 03 & K7/25, bước ra đường/bệnh viện là ra ngoài
    ),
    DtuCampus(
      id: '120_hoang_minh_thao',
      name: 'Cơ sở 120 Hoàng Minh Thảo',
      shortName: 'Hòa Khánh Nam',
      address: '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
      center: campusHoangMinhThao,
      radiusMeters: 80.0, // Chuẩn khuôn viên 120 Hoàng Minh Thảo theo Google Maps
    ),
  ];

  // Geofence & Gameplay rules (in meters)
  static const double allowedCampusRadiusMeters = 80.0;
  static const double spawnVisibilityRadiusMeters = 5.0; // Cò chỉ xuất hiện trong bán kính 5m xung quanh người dùng
  static const double maxCatchDistanceMeters = 2.5; // Bán kính bắt nới lên 2.5m để bù trừ sai số GPS thực tế ngoài trời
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

  // Active default tile provider
  static const String mapTileUrlTemplate = googleMapsTileUrlTemplate;
  static const List<String> mapSubdomains = googleMapsSubdomains;
  static const String osmTileUrlTemplate = esriTileUrlTemplate;
}
