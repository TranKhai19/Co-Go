import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../../../../core/config/app_config.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../data/models/active_spawn.dart';
import '../../../../data/models/co_type.dart';
import 'dtu_3d_buildings.dart';
import 'map3d_marker_images.dart';

/// Một khuôn viên cần vẽ (ranh giới geofence).
class Map3DCampusShape {
  final String id;
  final List<LatLng> points;
  final bool editing;
  const Map3DCampusShape({required this.id, required this.points, this.editing = false});
}

/// Điều khiển camera của [Map3DView] từ bên ngoài (MapScreen).
class Map3DController {
  _Map3DViewState? _state;

  double get zoom => _state?._zoom ?? 18.0;
  double get bearing => _state?._bearing ?? 0.0;
  bool get isReady => _state?._styleReady ?? false;

  /// Bay camera tới [center] ([zoom]), giữ góc nghiêng 3D.
  Future<void> move(LatLng center, double zoom, {bool fly = false}) async {
    await _state?._moveTo(center, zoom, fly: fly);
  }

  /// Xoay bản đồ về hướng Bắc.
  Future<void> resetNorth() async => _state?._resetNorth();
}

/// Bản đồ 3D (MapLibre GL + OpenFreeMap, KHÔNG cần API key).
/// Chạy trên Android, iOS và Web với cùng một mã nguồn.
class Map3DView extends StatefulWidget {
  final Map3DController controller;
  final LatLng initialCenter;
  final double initialZoom;

  final LatLng userPos;
  final bool showUser;
  final bool showRadar;

  /// Hướng điện thoại (độ, 0 = Bắc). null nếu thiết bị không có la bàn.
  final double? heading;

  /// Camera bám theo người chơi và xoay theo [heading].
  final bool followUser;

  final List<ActiveSpawn> spawns;
  final bool godMode;
  final List<Map3DCampusShape> campuses;
  final List<LatLng> editingVertices;
  final List<LatLng> heatmapPoints;
  final List<LatLng>? routeLine;
  final bool routeCatchable;

  final void Function(LatLng point) onMapTap;
  final void Function(ActiveSpawn spawn) onSpawnTap;
  final void Function(int index) onVertexTap;

  /// Người dùng tự kéo / xoay / zoom bản đồ (để MapScreen tắt chế độ bám theo).
  final VoidCallback? onUserGesture;

  const Map3DView({
    super.key,
    required this.controller,
    required this.initialCenter,
    this.initialZoom = 18.0,
    required this.userPos,
    required this.showUser,
    required this.showRadar,
    required this.heading,
    required this.followUser,
    required this.spawns,
    required this.godMode,
    required this.campuses,
    required this.editingVertices,
    required this.heatmapPoints,
    required this.routeLine,
    required this.routeCatchable,
    required this.onMapTap,
    required this.onSpawnTap,
    required this.onVertexTap,
    this.onUserGesture,
  });

  @override
  State<Map3DView> createState() => _Map3DViewState();
}

class _Map3DViewState extends State<Map3DView> {
  // Source / layer ids
  static const _srcCampusFloor = 'cogo-campus-floor';
  static const _srcCampusWalls = 'cogo-campus-walls';
  static const _srcDtuBuildings = 'cogo-dtu-buildings';
  static const _srcDtuLabels = 'cogo-dtu-labels';
  static const _srcHeat = 'cogo-heat';
  static const _srcRadar = 'cogo-radar';
  static const _srcPulse = 'cogo-radar-pulse';
  static const _srcRoute = 'cogo-route';
  static const _srcUser = 'cogo-user';
  static const _srcSpawns = 'cogo-spawns';
  static const _srcVertices = 'cogo-vertices';

  static const _layerSpawns = 'cogo-spawns-layer';
  static const _layerVertices = 'cogo-vertices-layer';

  ml.MapLibreMapController? _map;
  bool _styleReady = false;

  double _zoom = 18.0;
  double _bearing = 0.0;
  final Set<String> _images = {};
  final Map<String, int> _pushed = {}; // source -> hash dữ liệu đã đẩy
  Map<String, ActiveSpawn> _spawnById = {};
  int _spawnsPushGen = 0;

  Timer? _pulseTimer;
  final Stopwatch _pulseClock = Stopwatch()..start();

  // Throttle cho camera bám theo người chơi
  DateTime _lastCameraSync = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _cameraTrailing;
  LatLng? _lastCamTarget;
  double? _lastCamBearing;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _zoom = widget.initialZoom;
  }

  @override
  void didUpdateWidget(covariant Map3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._state = null;
      widget.controller._state = this;
    }
    if (_styleReady) {
      if (oldWidget.godMode != widget.godMode) {
        _pushed.remove(_srcSpawns);
      }
      _pushAll();
      _syncPulseTimer();
      if (widget.followUser) _syncCamera(force: !oldWidget.followUser);
    }
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    _pulseTimer?.cancel();
    _cameraTrailing?.cancel();
    _map?.onFeatureTapped.remove(_onFeatureTapped);
    super.dispose();
  }

  // ──────────────────────────────── Map lifecycle ────────────────────────────────

  void _onMapCreated(ml.MapLibreMapController controller) {
    _map = controller;
    controller.onFeatureTapped.add(_onFeatureTapped);
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    _pushed.clear();
    _images.clear();

    try {
      // 1. Nâng toàn bộ khối nhà xung quanh trên bản đồ thành 3D (tối thiểu 8m)
      // và tô màu ấm hài hòa để khối kiến trúc Đại học Duy Tân nổi bật ở trung tâm
      await map.setLayerProperties(
        'building-3d',
        const ml.FillExtrusionLayerProperties(
          fillExtrusionHeight: [
            'max',
            ['coalesce', ['get', 'render_height'], 8],
            8,
          ],
          fillExtrusionBase: ['coalesce', ['get', 'render_min_height'], 0],
          fillExtrusionColor: [
            'interpolate', ['linear'], ['coalesce', ['get', 'render_height'], 8],
            0, '#EFE4D9',
            15, '#E4D0BE',
            40, '#D4B9A2',
          ],
          fillExtrusionOpacity: 0.88,
          fillExtrusionVerticalGradient: true,
        ),
      );
    } catch (e) {
      debugPrint('[Map3D] building-3d restyle skipped: $e');
    }

    try {
      // 2. Ảnh cho avatar & nón hướng
      await map.addImage('cogo-user-avatar', await Map3DMarkerImages.userAvatar(), false,
          Map3DMarkerImages.pixelRatio);
      await map.addImage('cogo-heading', await Map3DMarkerImages.headingCone(), false,
          Map3DMarkerImages.pixelRatio);

      // 3. Sources (gồm cả khối kiến trúc 3D DTU & nhãn tòa nhà)
      for (final id in [
        _srcCampusFloor, _srcCampusWalls, _srcHeat, _srcRadar, _srcPulse,
        _srcRoute, _srcUser, _srcSpawns, _srcVertices,
      ]) {
        await map.addGeoJsonSource(id, _fc(const []));
      }
      await map.addGeoJsonSource(_srcDtuBuildings, Dtu3DBuildings.buildExtrusionsGeoJson());
      await map.addGeoJsonSource(_srcDtuLabels, Dtu3DBuildings.buildLabelsGeoJson());

      // 4. Layers (thứ tự = thứ tự vẽ từ dưới lên)
      await map.addFillLayer(
        _srcCampusFloor,
        'cogo-campus-floor-fill',
        const ml.FillLayerProperties(
          fillColor: ['get', 'color'],
          fillOpacity: ['get', 'opacity'],
        ),
        enableInteraction: false,
      );
      await map.addLineLayer(
        _srcCampusFloor,
        'cogo-campus-floor-line',
        const ml.LineLayerProperties(
          lineColor: ['get', 'color'],
          lineWidth: 3.0,
          lineBlur: 1.5,
          lineOpacity: 0.9,
        ),
        enableInteraction: false,
      );
      await map.addHeatmapLayer(
        _srcHeat,
        'cogo-heat-layer',
        const ml.HeatmapLayerProperties(
          heatmapRadius: ['interpolate', ['exponential', 2], ['zoom'], 14, 12, 20, 160],
          heatmapIntensity: 1.2,
          heatmapOpacity: 0.75,
          heatmapColor: [
            'interpolate', ['linear'], ['heatmap-density'],
            0, 'rgba(255,193,7,0)',
            0.3, 'rgba(255,193,7,0.5)',
            0.6, 'rgba(255,120,0,0.7)',
            1, 'rgba(229,57,69,0.9)',
          ],
        ),
      );
      await map.addFillLayer(
        _srcRadar,
        'cogo-radar-fill',
        const ml.FillLayerProperties(
          fillColor: ['get', 'color'],
          fillOpacity: ['get', 'opacity'],
        ),
        enableInteraction: false,
      );
      await map.addLineLayer(
        _srcRadar,
        'cogo-radar-line',
        const ml.LineLayerProperties(
          lineColor: ['get', 'color'],
          lineWidth: ['get', 'width'],
          lineOpacity: 0.85,
        ),
        enableInteraction: false,
      );
      await map.addFillLayer(
        _srcPulse,
        'cogo-pulse-fill',
        ml.FillLayerProperties(
          fillColor: _hex(GameColors.radarPulse),
          fillOpacity: ['get', 'fillOpacity'],
        ),
        enableInteraction: false,
      );
      await map.addLineLayer(
        _srcPulse,
        'cogo-pulse-line',
        ml.LineLayerProperties(
          lineColor: _hex(GameColors.radarPulse),
          lineWidth: 1.8,
          lineOpacity: ['get', 'lineOpacity'],
        ),
        enableInteraction: false,
      );
      await map.addLineLayer(
        _srcRoute,
        'cogo-route-casing',
        const ml.LineLayerProperties(
          lineColor: '#FFFFFF',
          lineWidth: 6.0,
          lineCap: 'round',
          lineOpacity: 0.9,
        ),
        enableInteraction: false,
      );
      await map.addLineLayer(
        _srcRoute,
        'cogo-route-line',
        const ml.LineLayerProperties(
          lineColor: ['get', 'color'],
          lineWidth: 3.5,
          lineCap: 'round',
          lineDasharray: [1.5, 1.2],
        ),
        enableInteraction: false,
      );
      // Khối kiến trúc 3D các tòa nhà tại 2 cơ sở ĐH Duy Tân (khớp 100% footprint thực tế)
      await map.addFillExtrusionLayer(
        _srcDtuBuildings,
        'cogo-dtu-buildings-layer',
        const ml.FillExtrusionLayerProperties(
          fillExtrusionColor: ['get', 'color'],
          fillExtrusionHeight: ['get', 'height'],
          fillExtrusionBase: ['get', 'base'],
          fillExtrusionOpacity: 1.0,
          fillExtrusionVerticalGradient: true,
        ),
        enableInteraction: false,
      );
      // Tường kính 3D bao quanh khuôn viên (vẽ sau mặt đất để nổi lên trên)
      await map.addFillExtrusionLayer(
        _srcCampusWalls,
        'cogo-campus-walls-layer',
        const ml.FillExtrusionLayerProperties(
          fillExtrusionColor: ['get', 'color'],
          fillExtrusionHeight: ['get', 'height'],
          fillExtrusionBase: 0,
          fillExtrusionOpacity: 0.55,
          fillExtrusionVerticalGradient: true,
        ),
        enableInteraction: false,
      );
      // Nhãn tên các tòa nhà & khu vực DTU (độ tương phản chuẩn bản đồ sáng, nằm dưới marker Cò)
      await map.addSymbolLayer(
        _srcDtuLabels,
        'cogo-dtu-labels-layer',
        const ml.SymbolLayerProperties(
          textField: ['get', 'name'],
          textFont: ['Noto Sans Bold'],
          textSize: ['interpolate', ['linear'], ['zoom'], 16, 10.5, 18, 12.5, 20, 14.0],
          textColor: [
            'match',
            ['get', 'kind'],
            'gate', '#991B1B',
            'courtyard', '#92400E',
            '#1E293B',
          ],
          textHaloColor: 'rgba(255,255,255,0.92)',
          textHaloWidth: 1.8,
          textAnchor: 'center',
          textMaxWidth: 10,
          textAllowOverlap: false,
          textIgnorePlacement: false,
        ),
        minzoom: 16.0,
        enableInteraction: false,
      );
      // Nón hướng nhìn: nằm phẳng trên mặt đất, xoay theo la bàn
      await map.addSymbolLayer(
        _srcUser,
        'cogo-user-heading',
        const ml.SymbolLayerProperties(
          iconImage: 'cogo-heading',
          iconRotate: ['get', 'heading'],
          iconRotationAlignment: 'map',
          iconPitchAlignment: 'map',
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
        filter: ['==', ['get', 'kind'], 'cone'],
        enableInteraction: false,
      );
      await map.addSymbolLayer(
        _srcUser,
        'cogo-user-avatar-layer',
        const ml.SymbolLayerProperties(
          iconImage: 'cogo-user-avatar',
          iconPitchAlignment: 'viewport',
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
        filter: ['==', ['get', 'kind'], 'avatar'],
        enableInteraction: false,
      );
      // Cò: billboard (luôn quay về camera), mũi ghim chạm đúng toạ độ
      await map.addSymbolLayer(
        _srcSpawns,
        _layerSpawns,
        ml.SymbolLayerProperties(
          iconImage: ['get', 'icon'],
          iconAnchor: 'bottom',
          iconPitchAlignment: 'viewport',
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
          iconSize: ['interpolate', ['linear'], ['zoom'], 15, 0.55, 18, 0.9, 20, 1.15],
          symbolSortKey: ['get', 'sort'],
          textField: ['get', 'label'],
          textFont: const ['Noto Sans Bold'],
          textSize: 11,
          textAnchor: 'top',
          textOffset: const [0, 0.3],
          textColor: '#FFFFFF',
          textHaloColor: ['get', 'labelColor'],
          textHaloWidth: 2.2,
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
      );
      await map.addCircleLayer(
        _srcVertices,
        _layerVertices,
        ml.CircleLayerProperties(
          circleRadius: 11,
          circleColor: _hex(Colors.amber.shade900),
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 2,
          circlePitchAlignment: 'viewport',
        ),
      );
      await map.addSymbolLayer(
        _srcVertices,
        'cogo-vertices-label',
        const ml.SymbolLayerProperties(
          textField: ['get', 'label'],
          textFont: ['Noto Sans Bold'],
          textSize: 11,
          textColor: '#FFFFFF',
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
        enableInteraction: false,
      );
    } catch (e, st) {
      debugPrint('[Map3D] style setup error: $e\n$st');
    }

    _styleReady = true;
    await _pushAll();
    _syncPulseTimer();
    _syncCamera(force: true);
  }

  // ──────────────────────────────── Data → GeoJSON ────────────────────────────────

  Future<void> _pushAll() async {
    if (!_styleReady || _map == null) return;
    await Future.wait([
      _pushCampuses(),
      _pushHeat(),
      _pushRadar(),
      _pushRoute(),
      _pushUser(),
      _pushSpawns(),
      _pushVertices(),
    ]);
  }

  Future<void> _set(String source, Map<String, dynamic> data, int hash) async {
    if (_pushed[source] == hash) return;
    _pushed[source] = hash;
    try {
      await _map?.setGeoJsonSource(source, data);
    } catch (e) {
      _pushed.remove(source);
      debugPrint('[Map3D] setGeoJsonSource($source) failed: $e');
    }
  }

  Future<void> _pushCampuses() async {
    final floor = <Map<String, dynamic>>[];
    final walls = <Map<String, dynamic>>[];
    for (final c in widget.campuses) {
      if (c.points.length < 2) continue;
      final color = c.editing ? _hex(Colors.amber.shade700) : _hex(GameColors.primary);
      if (c.points.length >= 3) {
        floor.add(_feature(
          _polygon(c.points),
          {'color': color, 'opacity': c.editing ? 0.18 : 0.07},
        ));
      }
      // Mỗi cạnh = một "tấm kính" mỏng được đùn lên 3D
      final n = c.points.length;
      final closed = n >= 3;
      for (int i = 0; i < (closed ? n : n - 1); i++) {
        final quad = _edgeQuad(c.points[i], c.points[(i + 1) % n], 0.7);
        walls.add(_feature(_polygon(quad), {
          'color': color,
          'height': c.editing ? 3.0 : AppConfig.geofenceWallHeightMeters,
        }));
      }
    }
    await _set(_srcCampusFloor, _fc(floor), Object.hashAll(widget.campuses.expand(
      (c) => [c.id, c.editing, ...c.points.map((p) => p.hashCode)],
    )));
    await _set(_srcCampusWalls, _fc(walls), Object.hashAll([
      'w', ...widget.campuses.expand((c) => [c.id, c.editing, ...c.points.map((p) => p.hashCode)]),
    ]));
  }

  Future<void> _pushHeat() async {
    final pts = widget.heatmapPoints;
    await _set(
      _srcHeat,
      _fc(pts.map((p) => _feature(_point(p), const {})).toList()),
      Object.hashAll(pts.map((p) => p.hashCode)),
    );
  }

  Future<void> _pushRadar() async {
    final features = <Map<String, dynamic>>[];
    if (widget.showRadar) {
      final u = widget.userPos;
      features
        ..add(_feature(_polygon(_circle(u, AppConfig.spawnVisibilityRadiusMeters)), {
          'color': _hex(GameColors.radarPulse),
          'opacity': 0.06,
          'width': 1.4,
        }))
        ..add(_feature(_polygon(_circle(u, AppConfig.maxCatchDistanceMeters)), {
          'color': _hex(GameColors.primary),
          'opacity': 0.14,
          'width': 2.0,
        }));
    }
    await _set(_srcRadar, _fc(features), Object.hash(widget.showRadar, widget.userPos));
  }

  Future<void> _pushPulseFrame() async {
    if (!widget.showRadar || _map == null) return;
    final t = (_pulseClock.elapsedMilliseconds % 2000) / 2000.0;
    final eased = Curves.easeOutQuad.transform(t);
    final radius = 0.5 + (AppConfig.spawnVisibilityRadiusMeters - 0.5) * eased;
    final opacity = 0.7 * (1 - eased);
    try {
      await _map!.setGeoJsonSource(
        _srcPulse,
        _fc([
          _feature(_polygon(_circle(widget.userPos, radius, segments: 40)), {
            'fillOpacity': opacity * 0.25,
            'lineOpacity': opacity,
          }),
        ]),
      );
    } catch (_) {}
  }

  void _syncPulseTimer() {
    if (widget.showRadar && _styleReady) {
      _pulseTimer ??= Timer.periodic(const Duration(milliseconds: 66), (_) => _pushPulseFrame());
    } else {
      _pulseTimer?.cancel();
      _pulseTimer = null;
      if (_styleReady) {
        _map?.setGeoJsonSource(_srcPulse, _fc(const [])).catchError((_) {});
      }
    }
  }

  Future<void> _pushRoute() async {
    final r = widget.routeLine;
    final features = <Map<String, dynamic>>[];
    if (r != null && r.length >= 2) {
      features.add(_feature(
        {
          'type': 'LineString',
          'coordinates': r.map(_coord).toList(),
        },
        {'color': widget.routeCatchable ? _hex(GameColors.success) : _hex(GameColors.primary)},
      ));
    }
    await _set(_srcRoute, _fc(features),
        Object.hash(Object.hashAll(r?.map((p) => p.hashCode) ?? const []), widget.routeCatchable));
  }

  Future<void> _pushUser() async {
    final features = <Map<String, dynamic>>[];
    if (widget.showUser) {
      if (widget.heading != null) {
        features.add(_feature(_point(widget.userPos), {
          'kind': 'cone',
          'heading': widget.heading!.roundToDouble(),
        }));
      }
      features.add(_feature(_point(widget.userPos), {'kind': 'avatar'}));
    }
    await _set(_srcUser, _fc(features),
        Object.hash(widget.showUser, widget.userPos, widget.heading?.round()));
  }

  Future<void> _pushSpawns() async {
    final map = _map;
    if (map == null) return;
    final gen = ++_spawnsPushGen;
    final spawns = List<ActiveSpawn>.of(widget.spawns);
    final godMode = widget.godMode;
    final features = <Map<String, dynamic>>[];
    final byId = <String, ActiveSpawn>{};

    for (final s in spawns) {
      if (!mounted || gen != _spawnsPushGen) return;
      final rarity = s.coType?.rarity;
      final sprite = s.coType?.spriteAsset ?? CoType.spriteAssetFor(s.coTypeId);
      final highlighted = s.isWithinRadar || godMode;
      final iconName =
          'cogo-co-${sprite.split('/').last}-${rarity ?? 'x'}-${s.isEventBoss ? 1 : 0}-${highlighted ? 1 : 0}';

      if (!_images.contains(iconName)) {
        _images.add(iconName);
        try {
          final bytes = await Map3DMarkerImages.coMarker(
            spriteAsset: sprite,
            rarity: rarity,
            isBoss: s.isEventBoss,
            highlighted: highlighted,
          );
          if (!mounted || gen != _spawnsPushGen) return;
          await map.addImage(iconName, bytes, false, Map3DMarkerImages.pixelRatio);
        } catch (e) {
          _images.remove(iconName);
          debugPrint('[Map3D] marker image failed: $e');
        }
      }

      if (!mounted || gen != _spawnsPushGen) return;
      final fid = 's_${s.id}';
      byId[fid] = s;
      final rarityColor = s.isEventBoss
          ? _hex(Colors.amber.shade900)
          : _hex(GameColors.getRarityColor(rarity));
      final String label;
      if (s.isEventBoss) {
        label = 'BOSS';
      } else if ((s.distanceToUser ?? double.infinity) <= AppConfig.maxCatchDistanceMeters) {
        label = 'BẮT NGAY';
      } else if (s.distanceToUser != null) {
        label = GeoUtils.formatDistance(s.distanceToUser!);
      } else {
        label = '';
      }

      features.add({
        'type': 'Feature',
        'id': fid,
        'geometry': _point(s.coordinates),
        'properties': {
          'icon': iconName,
          'label': label,
          'labelColor': rarityColor,
          'sort': s.isEventBoss ? 0 : 1,
        },
      });
    }
    if (!mounted || gen != _spawnsPushGen) return;
    _spawnById = byId;
    await _set(
      _srcSpawns,
      _fc(features),
      Object.hash(
        godMode,
        features.length,
        Object.hashAll(features.map((f) => Object.hash(
              f['id'],
              (f['properties'] as Map)['icon'],
              (f['properties'] as Map)['label'],
              Object.hashAll((f['geometry'] as Map)['coordinates'] as List),
            ))),
      ),
    );
  }

  Future<void> _pushVertices() async {
    final v = widget.editingVertices;
    final features = <Map<String, dynamic>>[
      for (int i = 0; i < v.length; i++)
        {
          'type': 'Feature',
          'id': 'v_$i',
          'geometry': _point(v[i]),
          'properties': {'label': '${i + 1}'},
        },
    ];
    await _set(_srcVertices, _fc(features), Object.hashAll(v.map((p) => p.hashCode)));
  }

  // ──────────────────────────────── Interaction ────────────────────────────────

  void _onFeatureTapped(
    math.Point<double> point,
    ml.LatLng coordinates,
    String id,
    String layerId,
    ml.Annotation? annotation,
  ) {
    if (id.startsWith('s_')) {
      final spawn = _spawnById[id];
      if (spawn != null) widget.onSpawnTap(spawn);
    } else if (id.startsWith('v_')) {
      final idx = int.tryParse(id.substring(2));
      if (idx != null) widget.onVertexTap(idx);
    }
  }

  void _onMapClick(math.Point<double> point, ml.LatLng latLng) {
    widget.onMapTap(LatLng(latLng.latitude, latLng.longitude));
  }

  // ──────────────────────────────── Camera ────────────────────────────────

  void _syncCamera({bool force = false}) {
    if (!_styleReady || !widget.followUser || _map == null) return;
    final target = widget.userPos;
    final bearing = widget.heading ?? _bearing;

    final moved = _lastCamTarget == null ||
        GeoUtils.distanceMeters(_lastCamTarget!, target) > 0.3;
    final turned = _lastCamBearing == null || _angleDiff(_lastCamBearing!, bearing) > 2.5;
    if (!force && !moved && !turned) return;

    final now = DateTime.now();
    final since = now.difference(_lastCameraSync);
    const minGap = Duration(milliseconds: 140);
    if (!force && since < minGap) {
      _cameraTrailing ??= Timer(minGap - since, () {
        _cameraTrailing = null;
        _syncCamera();
      });
      return;
    }
    _lastCameraSync = now;
    _lastCamTarget = target;
    _lastCamBearing = bearing;

    _map!
        .animateCamera(
          ml.CameraUpdate.newCameraPosition(ml.CameraPosition(
            target: ml.LatLng(target.latitude, target.longitude),
            zoom: _zoom,
            tilt: AppConfig.map3DPitch,
            bearing: bearing,
          )),
          duration: Duration(milliseconds: force ? 600 : 220),
        )
        .catchError((_) => false);
  }

  Future<void> _moveTo(LatLng center, double zoom, {bool fly = false}) async {
    final map = _map;
    if (map == null) return;
    _zoom = zoom;
    _lastCamTarget = null;
    try {
      await map.animateCamera(
        ml.CameraUpdate.newCameraPosition(ml.CameraPosition(
          target: ml.LatLng(center.latitude, center.longitude),
          zoom: zoom,
          tilt: AppConfig.map3DPitch,
          bearing: widget.followUser ? (widget.heading ?? _bearing) : _bearing,
        )),
        duration: Duration(milliseconds: fly ? 2200 : 700),
      );
    } catch (_) {}
  }

  Future<void> _resetNorth() async {
    final map = _map;
    final pos = map?.cameraPosition;
    if (map == null || pos == null) return;
    try {
      await map.animateCamera(
        ml.CameraUpdate.newCameraPosition(ml.CameraPosition(
          target: pos.target,
          zoom: pos.zoom,
          tilt: pos.tilt,
          bearing: 0,
        )),
        duration: const Duration(milliseconds: 500),
      );
    } catch (_) {}
  }

  // ──────────────────────────────── Build ────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ml.MapLibreMap(
      styleString: AppConfig.map3DStyleUrl,
      initialCameraPosition: ml.CameraPosition(
        target: ml.LatLng(widget.initialCenter.latitude, widget.initialCenter.longitude),
        zoom: widget.initialZoom,
        tilt: AppConfig.map3DPitch,
      ),
      minMaxZoomPreference: const ml.MinMaxZoomPreference(4.0, 20.5),
      trackCameraPosition: true,
      compassEnabled: false,
      attributionButtonPosition: ml.AttributionButtonPosition.bottomLeft,
      onMapCreated: _onMapCreated,
      onStyleLoadedCallback: _onStyleLoaded,
      onMapClick: _onMapClick,
      onCameraMoveStarted: (reason) {
        if (reason == ml.CameraMoveReason.gesture) widget.onUserGesture?.call();
      },
      onCameraMove: (pos) {
        _zoom = pos.zoom;
        _bearing = pos.bearing;
      },
      onCameraIdle: () {
        final pos = _map?.cameraPosition;
        if (pos != null) {
          _zoom = pos.zoom;
          _bearing = pos.bearing;
        }
      },
    );
  }

  // ──────────────────────────────── Geo helpers ────────────────────────────────

  static String _hex(Color c) {
    final argb = c.toARGB32();
    final rgb = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '#$rgb';
  }

  static double _angleDiff(double a, double b) {
    final d = ((a - b) % 360 + 360) % 360;
    return d > 180 ? 360 - d : d;
  }

  static List<double> _coord(LatLng p) => [p.longitude, p.latitude];

  static Map<String, dynamic> _point(LatLng p) => {'type': 'Point', 'coordinates': _coord(p)};

  static Map<String, dynamic> _polygon(List<LatLng> ring) {
    final coords = ring.map(_coord).toList();
    if (coords.isNotEmpty &&
        (coords.first[0] != coords.last[0] || coords.first[1] != coords.last[1])) {
      coords.add(coords.first);
    }
    return {'type': 'Polygon', 'coordinates': [coords]};
  }

  static Map<String, dynamic> _feature(Map<String, dynamic> geometry, Map<String, dynamic> props) =>
      {'type': 'Feature', 'geometry': geometry, 'properties': props};

  static Map<String, dynamic> _fc(List<Map<String, dynamic>> features) =>
      {'type': 'FeatureCollection', 'features': features};

  static const double _mPerDegLat = 111320.0;

  static List<LatLng> _circle(LatLng c, double meters, {int segments = 64}) {
    final cosLat = math.cos(c.latitude * math.pi / 180);
    return List.generate(segments, (i) {
      final t = 2 * math.pi * i / segments;
      return LatLng(
        c.latitude + meters * math.cos(t) / _mPerDegLat,
        c.longitude + meters * math.sin(t) / (_mPerDegLat * cosLat),
      );
    });
  }

  /// Hình chữ nhật mỏng dọc theo cạnh [a]→[b], dày [thickness] mét (để đùn thành tường).
  static List<LatLng> _edgeQuad(LatLng a, LatLng b, double thickness) {
    final cosLat = math.cos(a.latitude * math.pi / 180);
    final dx = (b.longitude - a.longitude) * _mPerDegLat * cosLat;
    final dy = (b.latitude - a.latitude) * _mPerDegLat;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.01) return [a, a, a];
    final nx = -dy / len * thickness / 2;
    final ny = dx / len * thickness / 2;
    LatLng off(LatLng p, double sx, double sy) => LatLng(
          p.latitude + sy / _mPerDegLat,
          p.longitude + sx / (_mPerDegLat * cosLat),
        );
    return [off(a, nx, ny), off(b, nx, ny), off(b, -nx, -ny), off(a, -nx, -ny)];
  }
}
