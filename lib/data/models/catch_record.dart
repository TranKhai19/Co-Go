class CatchRecord {
  final String id;
  final String coTypeId;
  final String coName;
  final String spriteAsset;
  final String rarity;
  final DateTime caughtAt;
  final double lat;
  final double lng;
  final String campusName;
  final int exp;

  const CatchRecord({
    required this.id,
    required this.coTypeId,
    required this.coName,
    required this.spriteAsset,
    required this.rarity,
    required this.caughtAt,
    required this.lat,
    required this.lng,
    required this.campusName,
    this.exp = 10,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'co_type_id': coTypeId,
      'co_name': coName,
      'sprite_asset': spriteAsset,
      'rarity': rarity,
      'caught_at': caughtAt.toIso8601String(),
      'lat': lat,
      'lng': lng,
      'campus_name': campusName,
      'exp': exp,
    };
  }

  factory CatchRecord.fromJson(Map<String, dynamic> json) {
    return CatchRecord(
      id: json['id']?.toString() ?? '',
      coTypeId: json['co_type_id']?.toString() ?? 'co_tan_sinh_vien',
      coName: json['co_name'] as String? ?? 'Cò DTU',
      spriteAsset: json['sprite_asset'] as String? ?? 'assets/images/mascot/co_mascot.png',
      rarity: json['rarity'] as String? ?? 'common',
      caughtAt: json['caught_at'] != null
          ? DateTime.tryParse(json['caught_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      lat: (json['lat'] as num?)?.toDouble() ?? 16.0746,
      lng: (json['lng'] as num?)?.toDouble() ?? 108.2228,
      campusName: json['campus_name'] as String? ?? 'Cơ sở DTU',
      exp: (json['exp'] as num?)?.toInt() ?? 10,
    );
  }
}

