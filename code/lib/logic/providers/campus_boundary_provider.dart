import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../data/repositories/campus_boundary_repository.dart';

final campusBoundaryRepoProvider = Provider<CampusBoundaryRepository>((ref) {
  return CampusBoundaryRepository();
});

class BoundaryState {
  final Map<String, List<LatLng>> campusBoundaries;
  final bool isDrawingMode;
  final String activeCampusId;
  final List<LatLng> editingPoints;
  final bool isSaving;
  final String? statusMessage;

  const BoundaryState({
    required this.campusBoundaries,
    this.isDrawingMode = false,
    this.activeCampusId = '120_hoang_minh_thao',
    this.editingPoints = const [],
    this.isSaving = false,
    this.statusMessage,
  });

  BoundaryState copyWith({
    Map<String, List<LatLng>>? campusBoundaries,
    bool? isDrawingMode,
    String? activeCampusId,
    List<LatLng>? editingPoints,
    bool? isSaving,
    String? statusMessage,
  }) {
    return BoundaryState(
      campusBoundaries: campusBoundaries ?? this.campusBoundaries,
      isDrawingMode: isDrawingMode ?? this.isDrawingMode,
      activeCampusId: activeCampusId ?? this.activeCampusId,
      editingPoints: editingPoints ?? this.editingPoints,
      isSaving: isSaving ?? this.isSaving,
      statusMessage: statusMessage,
    );
  }
}

class BoundaryNotifier extends StateNotifier<BoundaryState> {
  final CampusBoundaryRepository _repo;
  RealtimeChannel? _realtimeChannel;

  BoundaryNotifier(this._repo)
      : super(BoundaryState(
          campusBoundaries: {
            'quang_trung': AppConfig.campusQuangTrungPolygon,
            '120_hoang_minh_thao': AppConfig.campusHoangMinhThaoPolygon,
          },
        )) {
    loadBoundaries();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    final client = SupabaseService.client;
    if (client == null) return;

    try {
      _realtimeChannel = client
          .channel('public:campus_boundaries')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'campus_boundaries',
            callback: (payload) {
              final newRecord = payload.newRecord;
              final id = newRecord['id'] as String?;
              final rawPoly = newRecord['polygon'];
              if (id != null && rawPoly is List) {
                final List<LatLng> pts = [];
                for (final p in rawPoly) {
                  if (p is List && p.length >= 2) {
                    final lat = (p[0] as num).toDouble();
                    final lng = (p[1] as num).toDouble();
                    pts.add(LatLng(lat, lng));
                  }
                }
                if (pts.length >= 3) {
                  _repo.updateFromRemote(id, pts);
                  final updatedMap = Map<String, List<LatLng>>.from(state.campusBoundaries);
                  updatedMap[id] = pts;
                  state = state.copyWith(campusBoundaries: updatedMap);
                  debugPrint('[BoundaryNotifier] Realtime boundary updated for $id with ${pts.length} points.');
                }
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[BoundaryNotifier] Error subscribing to boundary realtime: $e');
    }
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  Future<void> loadBoundaries() async {
    final loaded = await _repo.fetchBoundaries();
    state = state.copyWith(campusBoundaries: loaded);
  }

  /// Bắt đầu chế độ vẽ ranh giới cho cơ sở được chọn
  void startDrawing(String campusId) {
    final current = state.campusBoundaries[campusId] ?? _repo.getPolygon(campusId);
    state = state.copyWith(
      isDrawingMode: true,
      activeCampusId: campusId,
      editingPoints: List<LatLng>.from(current),
      statusMessage: 'Chạm lên bản đồ để thêm điểm viền hoặc kéo các đỉnh viền.',
    );
  }

  /// Đổi cơ sở đang vẽ
  void changeActiveCampus(String campusId) {
    if (campusId == state.activeCampusId) return;
    final current = state.campusBoundaries[campusId] ?? _repo.getPolygon(campusId);
    state = state.copyWith(
      activeCampusId: campusId,
      editingPoints: List<LatLng>.from(current),
    );
  }

  /// Thêm điểm đỉnh mới vào polygon
  void addPoint(LatLng point) {
    if (!state.isDrawingMode) return;
    final updated = List<LatLng>.from(state.editingPoints)..add(point);
    state = state.copyWith(
      editingPoints: updated,
      statusMessage: 'Đã thêm điểm #${updated.length}. Cần ít nhất 3 điểm để tạo vùng kín.',
    );
  }

  /// Cập nhật tọa độ một đỉnh khi kéo di chuyển
  void updatePoint(int index, LatLng point) {
    if (!state.isDrawingMode || index < 0 || index >= state.editingPoints.length) return;
    final updated = List<LatLng>.from(state.editingPoints);
    updated[index] = point;
    state = state.copyWith(editingPoints: updated);
  }

  /// Xóa một đỉnh cụ thể
  void removePoint(int index) {
    if (!state.isDrawingMode || index < 0 || index >= state.editingPoints.length) return;
    final updated = List<LatLng>.from(state.editingPoints)..removeAt(index);
    state = state.copyWith(
      editingPoints: updated,
      statusMessage: 'Đã xóa điểm #${index + 1}. Còn lại ${updated.length} điểm.',
    );
  }

  /// Hoàn tác điểm vừa thêm gần nhất
  void undoLastPoint() {
    if (!state.isDrawingMode || state.editingPoints.isEmpty) return;
    final updated = List<LatLng>.from(state.editingPoints)..removeLast();
    state = state.copyWith(
      editingPoints: updated,
      statusMessage: 'Đã hoàn tác điểm cuối cùng. Còn lại ${updated.length} điểm.',
    );
  }

  /// Xóa toàn bộ điểm để vẽ lại từ đầu
  void clearPoints() {
    if (!state.isDrawingMode) return;
    state = state.copyWith(
      editingPoints: [],
      statusMessage: 'Đã xóa hết các đỉnh. Hãy chạm lên bản đồ để bắt đầu vẽ vùng mới.',
    );
  }

  /// Đặt lại ranh giới gốc ban đầu của trường
  Future<void> resetToDefault() async {
    final campusId = state.activeCampusId;
    final defaults = campusId == 'quang_trung'
        ? AppConfig.campusQuangTrungPolygon
        : AppConfig.campusHoangMinhThaoPolygon;

    state = state.copyWith(
      editingPoints: List<LatLng>.from(defaults),
      statusMessage: 'Đã khôi phục ranh giới gốc ban đầu.',
    );
  }

  /// Lưu ranh giới lên Supabase và đồng bộ hệ thống
  Future<bool> saveCurrentBoundary() async {
    if (state.editingPoints.length < 3) {
      state = state.copyWith(statusMessage: 'Không thể lưu: Đa giác phải có ít nhất 3 điểm!');
      return false;
    }

    state = state.copyWith(isSaving: true, statusMessage: 'Đang lưu ranh giới lên hệ thống...');
    final result = await _repo.saveBoundary(state.activeCampusId, state.editingPoints);

    final updatedMap = Map<String, List<LatLng>>.from(state.campusBoundaries);
    updatedMap[state.activeCampusId] = List<LatLng>.from(state.editingPoints);

    final msg = result.isSavedToCloud
        ? 'Lưu ranh giới lên máy chủ và thiết bị thành công!'
        : 'Đã lưu ranh giới vào bộ nhớ thiết bị thành công!';

    state = state.copyWith(
      campusBoundaries: updatedMap,
      isSaving: false,
      isDrawingMode: false,
      statusMessage: msg,
    );
    return result.isSuccess;
  }

  /// Thoát chế độ vẽ không lưu
  void cancelDrawing() {
    state = state.copyWith(
      isDrawingMode: false,
      editingPoints: [],
      statusMessage: null,
    );
  }
}

final boundaryProvider = StateNotifierProvider<BoundaryNotifier, BoundaryState>((ref) {
  final repo = ref.watch(campusBoundaryRepoProvider);
  return BoundaryNotifier(repo);
});
