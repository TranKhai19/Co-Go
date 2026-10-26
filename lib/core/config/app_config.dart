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
  // DTU Campus 120 Hoang Minh Thao, Hoa Khanh Nam, Lien Chieu, Da Nang
  static const LatLng campusHoangMinhThao = LatLng(16.06015, 108.15180);

  // DTU Campus 03 Quang Trung, Hai Chau, Da Nang
  static const LatLng campusQuangTrung = LatLng(16.07475, 108.22270);

  // Backward compatibility - Default to Hoa Khanh Nam
  static const LatLng campusCenter = campusHoangMinhThao;

  // Camera Bounds around Hoa Khanh Nam Campus (~800m boundary around center)
  static final LatLngBounds hoaKhanhNamBounds = LatLngBounds(
    const LatLng(16.05200, 108.14300), // South-West
    const LatLng(16.06800, 108.16050), // North-East
  );

  // Camera Bounds around 03 Quang Trung Campus (~800m boundary around center)
  static final LatLngBounds quangTrungBounds = LatLngBounds(
    const LatLng(16.06650, 108.21400), // South-West
    const LatLng(16.08250, 108.23100), // North-East
  );

  // Registered DTU Campuses (Hoa Khanh Nam prioritized as primary)
  static const List<DtuCampus> campuses = [
    DtuCampus(
      id: '120_hoang_minh_thao',
      name: 'Cơ sở 120 Hoàng Minh Thảo',
      shortName: 'Hòa Khánh Nam',
      address: '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
      center: campusHoangMinhThao,
      radiusMeters: 250.0,
    ),
    DtuCampus(
      id: '03_quang_trung',
      name: 'Cơ sở 03 Quang Trung',
      shortName: '03 Quang Trung',
      address: '03 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
      center: campusQuangTrung,
      radiusMeters: 250.0,
    ),
  ];

  // Geofence & Gameplay rules (in meters)
  static const double allowedCampusRadiusMeters = 250.0;
  static const double pulseRadarRadiusMeters = 25.0;
  static const double maxCatchDistanceMeters = 30.0;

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

  // Map Tile Providers
  // CartoDB Voyager: high contrast, beautiful vector-like raster tiles
  static const String mapTileUrlTemplate =
      'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';
  static const List<String> mapSubdomains = ['a', 'b', 'c', 'd'];

  // Alternative OpenStreetMap tiles
  static const String osmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
}
