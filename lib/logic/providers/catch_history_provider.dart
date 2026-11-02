import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/catch_record.dart';
import '../../data/repositories/catch_repository.dart';
import 'auth_provider.dart';

final catchRepositoryProvider = Provider<CatchRepository>((ref) {
  return CatchRepository();
});

class CatchHistoryState {
  final List<CatchRecord> records;
  final bool isLoading;
  final String? filterRarity;

  const CatchHistoryState({
    this.records = const [],
    this.isLoading = false,
    this.filterRarity,
  });

  List<CatchRecord> get filteredRecords {
    if (filterRarity == null || filterRarity == 'all') {
      return records;
    }
    return records.where((r) => r.rarity == filterRarity).toList();
  }

  int get totalExp => records.fold<int>(0, (sum, r) => sum + r.exp);

  CatchHistoryState copyWith({
    List<CatchRecord>? records,
    bool? isLoading,
    String? filterRarity,
    bool clearFilter = false,
  }) {
    return CatchHistoryState(
      records: records ?? this.records,
      isLoading: isLoading ?? this.isLoading,
      filterRarity: clearFilter ? null : (filterRarity ?? this.filterRarity),
    );
  }
}

class CatchHistoryNotifier extends StateNotifier<CatchHistoryState> {
  final CatchRepository _repository;
  final Ref _ref;

  CatchHistoryNotifier(this._repository, this._ref)
      : super(const CatchHistoryState(isLoading: true)) {
    loadHistory();
  }

  Future<void> loadHistory() async {
    state = state.copyWith(isLoading: true);
    final userId = _ref.read(authProvider).profile.id;
    final list = await _repository.fetchCatchHistory(userId: userId);
    state = state.copyWith(records: list, isLoading: false);
  }

  void setFilter(String? rarity) {
    if (rarity == 'all') {
      state = state.copyWith(clearFilter: true);
    } else {
      state = state.copyWith(filterRarity: rarity);
    }
  }
}

final catchHistoryProvider =
    StateNotifierProvider<CatchHistoryNotifier, CatchHistoryState>((ref) {
  final repo = ref.watch(catchRepositoryProvider);
  final notifier = CatchHistoryNotifier(repo, ref);

  // Tự động làm mới lịch sử khi có bắt Cò mới
  ref.listen(authProvider, (previous, next) {
    if (previous?.profile.totalCatches != next.profile.totalCatches) {
      notifier.loadHistory();
    }
  });

  return notifier;
});

