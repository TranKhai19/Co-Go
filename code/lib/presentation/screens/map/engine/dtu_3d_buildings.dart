/// Bộ dựng khối kiến trúc 3D (`fill-extrusion` GeoJSON) khớp 100% theo đúng
/// đường bao (footprint) tòa nhà thực tế từ OpenStreetMap / OpenFreeMap tại
/// 2 cơ sở Đại học Duy Tân:
/// 1. Cơ sở 120 Hoàng Minh Thảo (Hòa Khánh Nam): Khu A, B, C, D, E, F, G, Căn tin, Khu bảo vệ.
/// 2. Cơ sở 03 & K7/25 Quang Trung (Hải Châu): Cụm tòa nhà 03 Quang Trung & khối chữ U K7/25.
///
/// Mỗi tòa nhà được dựng nhiều lớp (đế sảnh → thân tầng → viền mái đỏ DTU)
/// trên **chính xác cùng 1 đa giác tọa độ thực tế** để không bao giờ bị lệch khung.
class Dtu3DBuildings {
  static const String _podiumColor = '#E2D4C6';
  static const String _wallLight = '#FBF7F2';
  static const String _wallWarm = '#F3E8DC';
  static const String _wallGlass = '#D2E4F5';
  static const String _dtuRoofRed = '#C81E2B';
  static const String _dtuRoofDark = '#991B1B';
  static const String _canteenRoof = '#D97706';
  static const String _guardRoof = '#475569';

  static Map<String, dynamic>? _cachedExtrusions;
  static Map<String, dynamic>? _cachedLabels;

  static Map<String, dynamic> buildExtrusionsGeoJson() {
    if (_cachedExtrusions != null) return _cachedExtrusions!;
    final features = <Map<String, dynamic>>[];

    for (final b in _allBuildings) {
      _addTieredFootprint(
        features,
        ringLngLat: b.ringLngLat,
        totalHeight: b.heightMeters,
        wallColor: b.wallColor,
        roofColor: b.roofColor,
      );
    }

    _cachedExtrusions = {
      'type': 'FeatureCollection',
      'features': features,
    };
    return _cachedExtrusions!;
  }

  static Map<String, dynamic> buildLabelsGeoJson() {
    if (_cachedLabels != null) return _cachedLabels!;
    final features = <Map<String, dynamic>>[];

    for (final b in _allBuildings) {
      if (b.label == null || b.label!.isEmpty) continue;
      final centroid = _centroidLngLat(b.ringLngLat);
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [centroid.$1, centroid.$2],
        },
        'properties': {
          'name': b.label,
          'kind': b.kind,
        },
      });
    }

    _cachedLabels = {
      'type': 'FeatureCollection',
      'features': features,
    };
    return _cachedLabels!;
  }

  static void _addTieredFootprint(
    List<Map<String, dynamic>> out, {
    required List<List<double>> ringLngLat,
    required double totalHeight,
    required String wallColor,
    required String roofColor,
  }) {
    if (ringLngLat.length < 4) return;

    // Công trình thấp (1 tầng: Căn tin, Khu bảo vệ) → thân + viền mái gọn
    if (totalHeight <= 6.5) {
      final roofBase = (totalHeight - 0.8).clamp(1.0, totalHeight);
      out.add(_extrusionFeature(ringLngLat, base: 0.0, height: roofBase, color: wallColor));
      out.add(_extrusionFeature(ringLngLat, base: roofBase, height: totalHeight, color: roofColor));
      return;
    }

    // Tòa nhà nhiều tầng: Đế sảnh (0 → 3.6m) → Thân chính → Viền mái đỏ DTU (1.4m trên cùng)
    const podiumTop = 3.6;
    const roofBand = 1.4;
    final bodyTop = (totalHeight - roofBand).clamp(podiumTop + 1.0, totalHeight);

    out.add(_extrusionFeature(ringLngLat, base: 0.0, height: podiumTop, color: _podiumColor));
    out.add(_extrusionFeature(ringLngLat, base: podiumTop, height: bodyTop, color: wallColor));
    out.add(_extrusionFeature(ringLngLat, base: bodyTop, height: totalHeight, color: roofColor));
  }

  static Map<String, dynamic> _extrusionFeature(
    List<List<double>> ringLngLat, {
    required double base,
    required double height,
    required String color,
  }) {
    final closed = List<List<double>>.from(ringLngLat);
    if (closed.first[0] != closed.last[0] || closed.first[1] != closed.last[1]) {
      closed.add(closed.first);
    }
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'Polygon',
        'coordinates': [closed],
      },
      'properties': {
        'base': base,
        'height': height,
        'color': color,
      },
    };
  }

  static (double, double) _centroidLngLat(List<List<double>> ring) {
    final count = ring.length > 1 &&
            ring.first[0] == ring.last[0] &&
            ring.first[1] == ring.last[1]
        ? ring.length - 1
        : ring.length;
    double sumLng = 0;
    double sumLat = 0;
    for (int i = 0; i < count; i++) {
      sumLng += ring[i][0];
      sumLat += ring[i][1];
    }
    return (sumLng / count, sumLat / count);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DỮ LIỆU ĐA GIÁC THỰC TẾ (OSM / OpenFreeMap Footprints)
  // ═══════════════════════════════════════════════════════════════════════════
  static const List<_BuildingSpec> _allBuildings = [
    // ── CƠ SỞ 120 HOÀNG MINH THẢO (HÒA KHÁNH NAM) ──────────────────────────
    // Khu A (Khối chữ E 21 đỉnh – OSM way 984184951)
    _BuildingSpec(
      label: 'Khu A',
      kind: 'building',
      heightMeters: 20.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.158239, 16.049225],
        [108.158266, 16.049142],
        [108.158590, 16.049240],
        [108.158614, 16.049168],
        [108.158284, 16.049067],
        [108.158322, 16.048954],
        [108.158653, 16.049055],
        [108.158677, 16.048984],
        [108.158349, 16.048884],
        [108.158376, 16.048803],
        [108.158810, 16.048936],
        [108.158783, 16.049018],
        [108.158713, 16.048997],
        [108.158691, 16.049066],
        [108.158759, 16.049087],
        [108.158721, 16.049201],
        [108.158652, 16.049180],
        [108.158627, 16.049253],
        [108.158706, 16.049277],
        [108.158679, 16.049360],
        [108.158239, 16.049225],
      ],
    ),
    // Khu B (OSM way 982766467)
    _BuildingSpec(
      label: 'Khu B',
      kind: 'building',
      heightMeters: 19.0,
      wallColor: _wallGlass,
      roofColor: _dtuRoofDark,
      ringLngLat: [
        [108.158111, 16.049462],
        [108.158402, 16.049548],
        [108.158214, 16.050136],
        [108.157923, 16.050050],
        [108.158111, 16.049462],
      ],
    ),
    // Khu C (5 tầng – OSM way 982766479)
    _BuildingSpec(
      label: 'Khu C',
      kind: 'building',
      heightMeters: 21.0,
      wallColor: _wallWarm,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.158815, 16.048913],
        [108.158851, 16.048805],
        [108.158418, 16.048671],
        [108.158382, 16.048780],
        [108.158815, 16.048913],
      ],
    ),
    // Khu D (5 tầng – OSM way 982766485)
    _BuildingSpec(
      label: 'Khu D',
      kind: 'building',
      heightMeters: 21.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.159352, 16.049078],
        [108.159392, 16.048960],
        [108.159781, 16.049082],
        [108.159741, 16.049200],
        [108.159352, 16.049078],
      ],
    ),
    // Khu E (5 tầng – OSM way 982766486)
    _BuildingSpec(
      label: 'Khu E',
      kind: 'building',
      heightMeters: 21.0,
      wallColor: _wallWarm,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.159839, 16.049219],
        [108.159877, 16.049105],
        [108.160280, 16.049229],
        [108.160241, 16.049343],
        [108.159839, 16.049219],
      ],
    ),
    // Khu F (5 tầng – OSM way 982766483)
    _BuildingSpec(
      label: 'Khu F',
      kind: 'building',
      heightMeters: 22.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.159166, 16.049576],
        [108.159251, 16.049303],
        [108.159668, 16.049423],
        [108.159583, 16.049696],
        [108.159166, 16.049576],
      ],
    ),
    // Khu G (5 tầng – OSM way 982766484)
    _BuildingSpec(
      label: 'Khu G',
      kind: 'building',
      heightMeters: 22.0,
      wallColor: _wallGlass,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.159658, 16.049715],
        [108.159743, 16.049450],
        [108.160238, 16.049597],
        [108.160152, 16.049863],
        [108.159658, 16.049715],
      ],
    ),
    // Căn tin HKN (1 tầng – OSM way 982766480)
    _BuildingSpec(
      label: 'Căn tin',
      kind: 'facility',
      heightMeters: 5.5,
      wallColor: _wallWarm,
      roofColor: _canteenRoof,
      ringLngLat: [
        [108.158320, 16.048879],
        [108.158219, 16.049202],
        [108.158139, 16.049179],
        [108.158240, 16.048855],
        [108.158320, 16.048879],
      ],
    ),
    // Khu bảo vệ Cổng 120 HMT (OSM way 982766489)
    _BuildingSpec(
      label: 'Cổng & Bảo vệ',
      kind: 'gate',
      heightMeters: 4.5,
      wallColor: _wallLight,
      roofColor: _guardRoof,
      ringLngLat: [
        [108.160426, 16.049356],
        [108.160438, 16.049315],
        [108.160476, 16.049325],
        [108.160464, 16.049366],
        [108.160426, 16.049356],
      ],
    ),

    // ── CƠ SỞ 03 & K7/25 QUANG TRUNG (HẢI CHÂU) ────────────────────────────
    // Khối chữ U K7/25 Quang Trung – Cánh Bắc (OSM way 1044435600)
    _BuildingSpec(
      label: 'K7/25 Quang Trung',
      kind: 'building',
      heightMeters: 24.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.223184, 16.074857],
        [108.223492, 16.074893],
        [108.223482, 16.074976],
        [108.223098, 16.074931],
        [108.223108, 16.074848],
        [108.223184, 16.074857],
      ],
    ),
    // Khối chữ U K7/25 Quang Trung – Cánh Tây kết nối (OSM way 1044435599)
    _BuildingSpec(
      label: null,
      kind: 'building',
      heightMeters: 24.0,
      wallColor: _wallWarm,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.223221, 16.074540],
        [108.223184, 16.074857],
        [108.223108, 16.074848],
        [108.223067, 16.074844],
        [108.223104, 16.074527],
        [108.223221, 16.074540],
      ],
    ),
    // Khối chữ U K7/25 Quang Trung – Cánh Nam (OSM way 1044435598)
    _BuildingSpec(
      label: 'Ban Đào tạo DTU',
      kind: 'building',
      heightMeters: 22.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.223542, 16.074506],
        [108.223533, 16.074575],
        [108.223221, 16.074540],
        [108.223104, 16.074527],
        [108.223112, 16.074457],
        [108.223542, 16.074506],
      ],
    ),
    // Tòa nhà mặt tiền 03 Quang Trung (OSM way 1553867335)
    _BuildingSpec(
      label: '03 Quang Trung',
      kind: 'building',
      heightMeters: 26.0,
      wallColor: _wallGlass,
      roofColor: _dtuRoofRed,
      ringLngLat: [
        [108.222598, 16.075252],
        [108.222832, 16.075293],
        [108.222888, 16.074998],
        [108.222654, 16.074957],
        [108.222598, 16.075252],
      ],
    ),
    // Khối nhà liền kề Đông Bắc Quang Trung (OSM way 743708538 & 743708537)
    _BuildingSpec(
      label: null,
      kind: 'building',
      heightMeters: 20.0,
      wallColor: _wallWarm,
      roofColor: _dtuRoofDark,
      ringLngLat: [
        [108.223000, 16.075236],
        [108.223076, 16.075252],
        [108.223134, 16.074998],
        [108.223058, 16.074982],
        [108.223000, 16.075236],
      ],
    ),
    _BuildingSpec(
      label: null,
      kind: 'building',
      heightMeters: 20.0,
      wallColor: _wallLight,
      roofColor: _dtuRoofDark,
      ringLngLat: [
        [108.223114, 16.075250],
        [108.223267, 16.075282],
        [108.223319, 16.075058],
        [108.223166, 16.075025],
        [108.223114, 16.075250],
      ],
    ),
  ];
}

class _BuildingSpec {
  final String? label;
  final String kind;
  final double heightMeters;
  final String wallColor;
  final String roofColor;
  final List<List<double>> ringLngLat;

  const _BuildingSpec({
    required this.label,
    required this.kind,
    required this.heightMeters,
    required this.wallColor,
    required this.roofColor,
    required this.ringLngLat,
  });
}
