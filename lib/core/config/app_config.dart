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
  // DTU Campus 03 & K7/25 Quang Trung, Hai Chau, Da Nang
  static const LatLng campusQuangTrung = LatLng(16.07475, 108.22270);
  static const LatLng campusK725QuangTrung = LatLng(16.07460, 108.21900);

  // DTU Campus 120 Hoang Minh Thao, Hoa Khanh Nam, Lien Chieu, Da Nang
  static const LatLng campusHoangMinhThao = LatLng(16.06015, 108.15180);

  // Default campus center - 03 Quang Trung (Hai Chau center)
  static const LatLng campusCenter = campusQuangTrung;

  // Camera Bounds around 03 Quang Trung Campus (~800m boundary around center)
  static final LatLngBounds quangTrungBounds = LatLngBounds(
    const LatLng(16.06650, 108.21400), // South-West
    const LatLng(16.08250, 108.23100), // North-East
  );

  // Camera Bounds around Hoa Khanh Nam Campus (~800m boundary around center)
  static final LatLngBounds hoaKhanhNamBounds = LatLngBounds(
    const LatLng(16.05200, 108.14300), // South-West
    const LatLng(16.06800, 108.16050), // North-East
  );

  // Camera Bounds covering both DTU Campuses across Da Nang city
  static final LatLngBounds daNangBounds = LatLngBounds(
    const LatLng(16.03000, 108.12000), // South-West
    const LatLng(16.10000, 108.26000), // North-East
  );

  // Registered DTU Campuses (Chính xác cho các cơ sở 03, K7/25 Quang Trung và 120 Hoàng Minh Thảo)
  static const List<DtuCampus> campuses = [
    DtuCampus(
      id: '03_quang_trung',
      name: 'Cơ sở 03 Quang Trung',
      shortName: '03 Quang Trung',
      address: '03 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
      center: campusQuangTrung,
      radiusMeters: 180.0,
    ),
    DtuCampus(
      id: 'k7_25_quang_trung',
      name: 'Cơ sở K7/25 Quang Trung',
      shortName: 'K7/25 Quang Trung',
      address: 'K7/25 Quang Trung, P. Thạch Thang, Q. Hải Châu, Đà Nẵng',
      center: campusK725QuangTrung,
      radiusMeters: 160.0,
    ),
    DtuCampus(
      id: '120_hoang_minh_thao',
      name: 'Cơ sở 120 Hoàng Minh Thảo',
      shortName: '120 Hoàng Minh Thảo',
      address: '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
      center: campusHoangMinhThao,
      radiusMeters: 200.0,
    ),
  ];

  // Geofence & Gameplay rules (in meters)
  static const double allowedCampusRadiusMeters = 200.0;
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
