import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/supabase_client.dart';
import '../../data/models/co_type.dart';
import 'auth_provider.dart';

class CollectionState {
  final List<CoType> allTypes;
  final Set<String> unlockedIds;
  final bool isLoading;
  final String selectedFilter; // 'all', 'common', 'rare', 'very_rare', 'boss'

  const CollectionState({
    this.allTypes = const [],
    this.unlockedIds = const {},
    this.isLoading = false,
    this.selectedFilter = 'all',
  });

  int get unlockedCount => unlockedIds.length;
  int get totalCount => allTypes.length;

  List<CoType> get filteredTypes {
    if (selectedFilter == 'all') return allTypes;
    return allTypes.where((c) => c.rarity == selectedFilter).toList();
  }

  bool isUnlocked(String coId) => unlockedIds.contains(coId);

  CollectionState copyWith({
    List<CoType>? allTypes,
    Set<String>? unlockedIds,
    bool? isLoading,
    String? selectedFilter,
  }) {
    return CollectionState(
      allTypes: allTypes ?? this.allTypes,
      unlockedIds: unlockedIds ?? this.unlockedIds,
      isLoading: isLoading ?? this.isLoading,
      selectedFilter: selectedFilter ?? this.selectedFilter,
    );
  }
}

class CollectionNotifier extends StateNotifier<CollectionState> {
  final Ref _ref;

  CollectionNotifier(this._ref)
      : super(CollectionState(
          allTypes: CoType.allPokedex(),
          unlockedIds: {'co_tan_sinh_vien', 'co_trang', 'co_diem_danh_ho'},
        )) {
    loadCollection();
  }

  Future<void> loadCollection() async {
    state = state.copyWith(isLoading: true);
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;

    Set<String> caughtSet = {'co_tan_sinh_vien', 'co_trang', 'co_diem_danh_ho'};

    if (client != null && user != null) {
      try {
        final res = await client
            .from('user_catches')
            .select('co_type_id')
            .eq('user_id', user.id);

        if (res is List && res.isNotEmpty) {
          caughtSet = res.map((r) => r['co_type_id'] as String).toSet();
        }
      } catch (_) {}
    } else {
      // Local fallback: unlock species based on total catches count
      final catches = _ref.read(authProvider).profile.totalCatches;
      final all = CoType.allPokedex();
      final unlockCount = (catches.clamp(1, all.length));
      caughtSet = all.take(unlockCount).map((c) => c.id).toSet();
    }

    state = state.copyWith(
      allTypes: CoType.allPokedex(),
      unlockedIds: caughtSet,
      isLoading: false,
    );
  }

  void setFilter(String filter) {
    state = state.copyWith(selectedFilter: filter);
  }

  void unlockCo(String coId) {
    final updated = Set<String>.from(state.unlockedIds)..add(coId);
    state = state.copyWith(unlockedIds: updated);
  }
}

final collectionProvider =
    StateNotifierProvider<CollectionNotifier, CollectionState>((ref) {
  return CollectionNotifier(ref);
});
