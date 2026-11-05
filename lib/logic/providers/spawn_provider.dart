import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../../data/models/active_spawn.dart';
import '../../data/repositories/spawn_repository.dart';
import 'location_provider.dart';

final spawnRepositoryProvider = Provider<SpawnRepository>((ref) {
  return SpawnRepository();
});

class SpawnState {
  final List<ActiveSpawn> spawns;
  final bool isLoading;
  final String? error;

  const SpawnState({
    this.spawns = const [],
    this.isLoading = false,
    this.error,
  });

  SpawnState copyWith({
    List<ActiveSpawn>? spawns,
    bool? isLoading,
    String? error,
  }) {
    return SpawnState(
      spawns: spawns ?? this.spawns,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class SpawnNotifier extends StateNotifier<SpawnState> {
  final SpawnRepository _repository;
  final Ref _ref;
  RealtimeChannel? _realtimeChannel;

  SpawnNotifier(this._repository, this._ref) : super(const SpawnState(isLoading: true)) {
    loadSpawns();
    _subscribeRealtimeSpawns();
  }

  void _subscribeRealtimeSpawns() {
    final client = SupabaseService.client;
    if (client == null) return;

    try {
      _realtimeChannel = client.channel('spawns_realtime');

      // 1. Broadcast sự kiện co_caught (siêu tốc độ giữa các máy sinh viên)
      _realtimeChannel?.onBroadcast(
        event: 'co_caught',
        callback: (payload) {
          final spawnId = payload['spawn_id'] as String?;
          if (spawnId != null) {
            debugPrint('[RealtimeSpawn] Nhận broadcast Cò đã bị bắt: $spawnId');
            removeCaughtSpawn(spawnId);
          }
        },
      );

      // 2. Lắng nghe thay đổi trực tiếp từ database Postgres (PostgresChangeEvent)
      _realtimeChannel?.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'active_spawns',
        callback: (payload) {
          final newRecord = payload.newRecord;
          final eventType = payload.eventType;

          if (eventType == PostgresChangeEvent.delete) {
            final oldId = payload.oldRecord['id'] as String?;
            if (oldId != null) {
              removeCaughtSpawn(oldId);
            }
          } else if (newRecord.isNotEmpty) {
            final id = newRecord['id'] as String?;
            final isActive = newRecord['is_active'] as bool?;
            if (id != null && isActive == false) {
              debugPrint('[RealtimeSpawn] Database sync Cò đã hết active: $id');
              removeCaughtSpawn(id);
            } else if (id != null && isActive == true) {
              // Cò mới xuất hiện hoặc được admin spawn lại
              loadSpawns();
            }
          }
        },
      );

      _realtimeChannel?.subscribe();
    } catch (e) {
      debugPrint('[RealtimeSpawn] Lỗi đăng ký Realtime Spawns: $e');
    }
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  Future<void> loadSpawns() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final rawSpawns = await _repository.fetchActiveSpawns();
      final locState = _ref.read(locationProvider);

      // Chỉ tính khoảng cách đến người dùng khi ĐÃ CÓ GPS THẬT từ thiết bị
      final enrichedSpawns = rawSpawns.map((s) {
        final dist = locState.hasRealGpsFix
            ? GeoUtils.distanceMeters(locState.currentPosition, s.coordinates)
            : double.infinity;
        return s.copyWith(distanceToUser: dist);
      }).toList();

      state = state.copyWith(spawns: enrichedSpawns, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void updateDistances() {
    final locState = _ref.read(locationProvider);
    final updated = state.spawns.map((s) {
      final dist = locState.hasRealGpsFix
          ? GeoUtils.distanceMeters(locState.currentPosition, s.coordinates)
          : double.infinity;
      return s.copyWith(distanceToUser: dist);
    }).toList();
    state = state.copyWith(spawns: updated);
  }

  void removeCaughtSpawn(String spawnId) {
    _repository.markSpawnInactive(spawnId);
    state = state.copyWith(
      spawns: state.spawns.where((s) => s.id != spawnId).toList(),
    );
  }

  /// Reset all storks appearances/spawns back to active
  Future<void> resetAllSpawns() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repository.resetSpawns();
      await loadSpawns();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Reset spawns for a specific campus (e.g. '03_quang_trung')
  Future<void> resetCampusSpawns(String campusId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      _repository.resetSpawnsForCampus(campusId);
      await loadSpawns();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Filter active spawns belonging to a specific campus
  List<ActiveSpawn> getSpawnsForCampus(String campusId) {
    return _repository.getSpawnsForCampus(campusId, activeOnly: true);
  }

  int get maxSpawnsLimit => _repository.maxActiveSpawns;

  /// Điều chỉnh giới hạn số lượng Cò tối đa (Admin)
  Future<void> updateMaxSpawns(int limit) async {
    await _repository.setMaxSpawnsLimit(limit);
    await loadSpawns();
  }

  /// Tái tạo và rải Cò ngẫu nhiên trong khuôn viên (Admin)
  Future<void> adminRespawnCampus(String campusId, int count, {bool clearExisting = true}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repository.adminRespawnForCampus(campusId, count, clearExisting: clearExisting);
      await loadSpawns();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Xóa toàn bộ Cò trên bản đồ (Admin)
  Future<void> adminClearAllSpawns() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repository.adminClearAllSpawns();
      await loadSpawns();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Tự động loại bỏ các Cò nằm ngoài ranh giới đa giác mới của Admin
  Future<int> pruneSpawnsOutsideBoundary(String campusId, List<LatLng> boundary) async {
    final count = await _repository.pruneSpawnsOutsideBoundary(campusId, boundary);
    await loadSpawns();
    return count;
  }

  /// Kích hoạt Cò Boss Đặc Biệt (Drop Event Spawn) cho Admin
  Future<List<ActiveSpawn>> dropEventBoss({
    required String campusId,
    LatLng? targetLocation,
    int count = 1,
    String? customTitle,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final bosses = await _repository.dropEventBoss(
        campusId: campusId,
        targetLocation: targetLocation,
        count: count,
        customTitle: customTitle,
      );
      await loadSpawns();
      return bosses;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return [];
    }
  }

  /// Xóa / Thu hồi 1 Cò chỉ định (Admin)
  Future<void> adminDeleteSpawn(String spawnId) async {
    await _repository.adminDeleteSpawn(spawnId);
    state = state.copyWith(
      spawns: state.spawns.where((s) => s.id != spawnId).toList(),
    );
  }

  /// Lấy thống kê bắt Cò Realtime hôm nay (Analytics)
  Future<Map<String, dynamic>> getLiveCatchAnalytics() async {
    return _repository.getLiveCatchAnalytics();
  }

  /// Get spawn frequency & rarity distribution stats for a campus
  SpawnFrequencyStats getSpawnStats([String? campusId]) {
    return _repository.getSpawnFrequencyStats(campusId);
  }
}

final spawnProvider = StateNotifierProvider<SpawnNotifier, SpawnState>((ref) {
  final repo = ref.watch(spawnRepositoryProvider);
  final notifier = SpawnNotifier(repo, ref);

  // Automatically recalculate distances whenever user location changes or GPS is fixed
  ref.listen(locationProvider, (previous, next) {
    if (previous?.currentPosition != next.currentPosition ||
        previous?.hasRealGpsFix != next.hasRealGpsFix) {
      notifier.updateDistances();
    }
  });

  return notifier;
});

/// Filtered list of spawns within 25m radar range
final nearbySpawnsProvider = Provider<List<ActiveSpawn>>((ref) {
  final spawns = ref.watch(spawnProvider).spawns;
  return spawns.where((s) => s.isWithinRadar).toList();
});

/// Spawn frequency statistics for the currently selected or nearest campus
final currentCampusSpawnStatsProvider = Provider<SpawnFrequencyStats>((ref) {
  final locationState = ref.watch(locationProvider);
  final repo = ref.watch(spawnRepositoryProvider);
  final campusId = locationState.currentCampus?.id ?? '03_quang_trung';
  // Re-evaluate when spawns change
  ref.watch(spawnProvider);
  return repo.getSpawnFrequencyStats(campusId);
});
