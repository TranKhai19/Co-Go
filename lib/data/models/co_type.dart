class CoType {
  final String id;
  final String name;
  final String titleVi;
  final String description;
  final String rarity; // common, rare, very_rare, boss
  final double baseCatchRate; // 0.05 to 1.00
  final double moveSpeed; // 1.0 to 4.0
  final String? spriteSvg;

  const CoType({
    required this.id,
    required this.name,
    required this.titleVi,
    required this.description,
    required this.rarity,
    required this.baseCatchRate,
    this.moveSpeed = 1.0,
    this.spriteSvg,
  });

  factory CoType.fromJson(Map<String, dynamic> json) {
    return CoType(
      id: json['id'] as String,
      name: json['name'] as String,
      titleVi: json['title_vi'] as String? ?? '',
      description: json['description'] as String? ?? '',
      rarity: json['rarity'] as String? ?? 'common',
      baseCatchRate: (json['base_catch_rate'] as num?)?.toDouble() ?? 0.5,
      moveSpeed: (json['move_speed'] as num?)?.toDouble() ?? 1.0,
      spriteSvg: json['sprite_svg'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'title_vi': titleVi,
      'description': description,
      'rarity': rarity,
      'base_catch_rate': baseCatchRate,
      'move_speed': moveSpeed,
      'sprite_svg': spriteSvg,
    };
  }
}
