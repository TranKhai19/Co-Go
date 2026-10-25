import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  SpawnNotifier(this._repository, this._ref)
    : super(const SpawnState(isLoading: true)) {
    loadSpawns();
  }

  Future<void> loadSpawns() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final rawSpawns = await _repository.fetchActiveSpawns();
      final userPos = _ref.read(locationProvider).currentPosition;

      final enrichedSpawns = rawSpawns.map((s) {
        final dist = GeoUtils.distanceMeters(userPos, s.coordinates);
        return s.copyWith(distanceToUser: dist);
      }).toList();

      state = state.copyWith(spawns: enrichedSpawns, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void updateDistances() {
    final userPos = _ref.read(locationProvider).currentPosition;
    final updated = state.spawns.map((s) {
      final dist = GeoUtils.distanceMeters(userPos, s.coordinates);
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
}

final spawnProvider = StateNotifierProvider<SpawnNotifier, SpawnState>((ref) {
  final repo = ref.watch(spawnRepositoryProvider);
  final notifier = SpawnNotifier(repo, ref);

  // Automatically recalculate distances whenever user location changes
  ref.listen(locationProvider, (previous, next) {
    if (previous?.currentPosition != next.currentPosition) {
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
