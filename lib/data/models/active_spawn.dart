import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import 'co_type.dart';

class ActiveSpawn {
  final String id;
  final String coTypeId;
  final double lat;
  final double lng;
  final bool isActive;
  final DateTime expiresAt;
  final CoType? coType;
  final double? distanceToUser;
  final Map<String, dynamic>? metadata;

  const ActiveSpawn({
    required this.id,
    required this.coTypeId,
    required this.lat,
    required this.lng,
    required this.isActive,
    required this.expiresAt,
    this.coType,
    this.distanceToUser,
    this.metadata,
  });

  LatLng get coordinates => LatLng(lat, lng);

  /// Cò sự kiện đặc biệt thả bởi Admin
  bool get isEventBoss =>
      metadata?['is_event_boss'] == true ||
      id.contains('boss-event') ||
      metadata?['event_name'] != null;

  /// Cò chỉ xuất hiện khi nằm trong bán kính 5m xung quanh người dùng
  bool get isVisible =>
      (distanceToUser ?? double.infinity) <= AppConfig.spawnVisibilityRadiusMeters;

  /// Chỉ cho phép bắt khi nằm trong bán kính 2.5m (bù trừ sai số GPS)
  bool get isCatchable =>
      (distanceToUser ?? double.infinity) <= AppConfig.maxCatchDistanceMeters;

  /// Chỉ cho phép tương tác / bắt khi ở trong phạm vi bắt (backward compatibility)
  bool get isWithinRadar => isCatchable;

  ActiveSpawn copyWith({
    String? id,
    String? coTypeId,
    double? lat,
    double? lng,
    bool? isActive,
    DateTime? expiresAt,
    CoType? coType,
    double? distanceToUser,
    Map<String, dynamic>? metadata,
  }) {
    return ActiveSpawn(
      id: id ?? this.id,
      coTypeId: coTypeId ?? this.coTypeId,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      isActive: isActive ?? this.isActive,
      expiresAt: expiresAt ?? this.expiresAt,
      coType: coType ?? this.coType,
      distanceToUser: distanceToUser ?? this.distanceToUser,
      metadata: metadata ?? this.metadata,
    );
  }

  factory ActiveSpawn.fromJson(Map<String, dynamic> json) {
    // Handle coordinates from either lat/lng fields (from view) or PostGIS GeoJSON
    double parsedLat = 16.04929;
    double parsedLng = 108.16010;

    if (json['lat'] != null && json['lng'] != null) {
      parsedLat = (json['lat'] as num).toDouble();
      parsedLng = (json['lng'] as num).toDouble();
    } else if (json['geom'] is Map && json['geom']['coordinates'] is List) {
      final coords = json['geom']['coordinates'] as List;
      if (coords.length >= 2) {
        parsedLng = (coords[0] as num).toDouble();
        parsedLat = (coords[1] as num).toDouble();
      }
    }

    // CoType can be populated from view or joined co_types relation
    CoType? parsedCoType;
    if (json['co_name'] != null || json['title_vi'] != null) {
      parsedCoType = CoType(
        id: json['co_type_id'] as String? ?? 'unknown',
        name: json['co_name'] as String? ?? 'Cò DTU',
        titleVi: json['title_vi'] as String? ?? '',
        description: json['description'] as String? ?? '',
        rarity: json['rarity'] as String? ?? 'common',
        baseCatchRate: (json['base_catch_rate'] as num?)?.toDouble() ?? 0.5,
        moveSpeed: (json['move_speed'] as num?)?.toDouble() ?? 1.0,
      );
    } else if (json['co_types'] is Map<String, dynamic>) {
      parsedCoType = CoType.fromJson(json['co_types'] as Map<String, dynamic>);
    }

    return ActiveSpawn(
      id: json['id'] as String,
      coTypeId: json['co_type_id'] as String,
      lat: parsedLat,
      lng: parsedLng,
      isActive: json['is_active'] as bool? ?? true,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'] as String) ??
              DateTime.now().add(const Duration(hours: 2))
          : DateTime.now().add(const Duration(hours: 2)),
      coType: parsedCoType,
      metadata: json['metadata'] is Map<String, dynamic>
          ? json['metadata'] as Map<String, dynamic>
          : null,
    );
  }
}
