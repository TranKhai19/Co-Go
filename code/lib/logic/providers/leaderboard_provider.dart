import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';
import '../../data/models/leaderboard_entry.dart';
import '../../data/repositories/leaderboard_repository.dart';
import 'auth_provider.dart';

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepository();
});

class LeaderboardState {
  final List<LeaderboardEntry> entries;
  final bool isLoading;
  final String? error;

  const LeaderboardState({
    this.entries = const [],
    this.isLoading = false,
    this.error,
  });

  LeaderboardEntry? getEntryByUserId(String userId) {
    try {
      return entries.firstWhere((e) => e.userId == userId);
    } catch (_) {
      return null;
    }
  }

  LeaderboardState copyWith({
    List<LeaderboardEntry>? entries,
    bool? isLoading,
    String? error,
  }) {
    return LeaderboardState(
      entries: entries ?? this.entries,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  final LeaderboardRepository _repository;
  final Ref _ref;
  RealtimeChannel? _realtimeChannel;

  LeaderboardNotifier(this._repository, this._ref)
      : super(const LeaderboardState(isLoading: true)) {
    loadLeaderboard();
    _subscribeRealtime();
  }

  Future<void> loadLeaderboard() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final currentUserId = _ref.read(authProvider).profile.id;
      final rawList = await _repository.fetchLeaderboard(currentUserId: currentUserId);

      // Đảm bảo người dùng hiện tại có mặt trong bảng xếp hạng
      final authProfile = _ref.read(authProvider).profile;
      var list = List<LeaderboardEntry>.from(rawList);

      final userIndex = list.indexWhere((e) => e.userId == authProfile.id);
      if (userIndex != -1) {
        // Cập nhật số Cò & avatar mới nhất của người dùng
        list[userIndex] = list[userIndex].copyWith(
          totalCatches: authProfile.totalCatches,
          fullName: authProfile.fullName,
          studentId: authProfile.studentId,
          role: authProfile.role,
          avatarUrl: authProfile.avatarUrl,
          isCurrentUser: true,
        );
      } else {
        // Thêm người dùng vào danh sách nếu chưa có
        list.add(
          LeaderboardEntry(
            rank: list.length + 1,
            userId: authProfile.id,
            fullName: authProfile.fullName,
            studentId: authProfile.studentId,
            totalCatches: authProfile.totalCatches,
            vouchersUnlocked: (authProfile.totalCatches / 3).floor(),
            role: authProfile.role,
            avatarUrl: authProfile.avatarUrl,
            isCurrentUser: true,
          ),
        );
      }

      // Sắp xếp lại danh sách theo số Cò giảm dần
      list.sort((a, b) => b.totalCatches.compareTo(a.totalCatches));

      // Gán lại rank 1, 2, 3...
      final ranked = List.generate(list.length, (i) {
        final item = list[i];
        final isCurrent = item.userId == authProfile.id;
        return item.copyWith(rank: i + 1, isCurrentUser: isCurrent);
      });

      state = state.copyWith(entries: ranked, isLoading: false);
    } catch (e) {
      debugPrint('[LeaderboardNotifier] Error loading leaderboard: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void _subscribeRealtime() {
    final client = SupabaseService.client;
    if (client == null) return;

    try {
      _realtimeChannel = client.channel('leaderboard_realtime');

      // Lắng nghe broadcast khi có người bắt Cò
      _realtimeChannel?.onBroadcast(
        event: 'co_caught',
        callback: (_) {
          debugPrint('[LeaderboardNotifier] Nhận broadcast Cò bị bắt -> Cập nhật bảng xếp hạng');
          loadLeaderboard();
        },
      );

      // Lắng nghe Postgres changes trên profiles
      _realtimeChannel?.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'profiles',
        callback: (_) {
          loadLeaderboard();
        },
      );

      _realtimeChannel?.subscribe();
    } catch (e) {
      debugPrint('[LeaderboardNotifier] Realtime subscription error: $e');
    }
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }
}

final leaderboardProvider =
    StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  final repo = ref.watch(leaderboardRepositoryProvider);
  final notifier = LeaderboardNotifier(repo, ref);

  // Tự động tải lại bảng xếp hạng khi profile người dùng thay đổi (vừa bắt thêm Cò, đổi tên, đổi avatar)
  ref.listen(authProvider, (previous, next) {
    if (previous?.profile.totalCatches != next.profile.totalCatches ||
        previous?.profile.fullName != next.profile.fullName ||
        previous?.profile.avatarUrl != next.profile.avatarUrl) {
      notifier.loadLeaderboard();
    }
  });

  return notifier;
});

