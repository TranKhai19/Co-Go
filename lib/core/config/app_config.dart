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
  // DTU Campus 03 Quang Trung, Hai Chau, Da Nang
  static const LatLng campusQuangTrung = LatLng(16.07475, 108.22270);

  // DTU Campus 120 Hoang Minh Thao, Hoa Khanh Nam, Lien Chieu, Da Nang
  static const LatLng campusHoangMinhThao = LatLng(16.06015, 108.15180);

  // Backward compatibility
  static const LatLng campusCenter = campusHoangMinhThao;

  // Registered DTU Campuses
  static const List<DtuCampus> campuses = [
    DtuCampus(
      id: '03_quang_trung',
      name: 'Cơ sở 03 Quang Trung',
      shortName: '03 Quang Trung',
      address: '03 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
      center: campusQuangTrung,
      radiusMeters: 250.0,
    ),
    DtuCampus(
      id: '120_hoang_minh_thao',
      name: 'Cơ sở 120 Hoàng Minh Thảo',
      shortName: '120 Hoàng Minh Thảo',
      address: '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
      center: campusHoangMinhThao,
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
    defaultValue: 'https://tqbpxbccaelqavkogmzx.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'public-anon-key-placeholder',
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
