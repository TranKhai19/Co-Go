import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/reward.dart';
import '../../data/repositories/reward_repository.dart';

final rewardRepositoryProvider = Provider<RewardRepository>((ref) {
  return RewardRepository();
});

class RewardState {
  final List<RewardMilestone> rewards;
  final bool isLoading;

  const RewardState({
    this.rewards = const [],
    this.isLoading = false,
  });

  RewardState copyWith({
    List<RewardMilestone>? rewards,
    bool? isLoading,
  }) {
    return RewardState(
      rewards: rewards ?? this.rewards,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class RewardNotifier extends StateNotifier<RewardState> {
  final RewardRepository _repository;

  RewardNotifier(this._repository) : super(const RewardState(isLoading: true)) {
    loadRewards();
  }

  Future<void> loadRewards() async {
    state = state.copyWith(isLoading: true);
    final list = await _repository.fetchRewards();
    state = state.copyWith(rewards: list, isLoading: false);
  }

  /// Thêm voucher mới (Admin)
  Future<bool> addReward(RewardMilestone reward) async {
    final success = await _repository.createReward(reward);
    if (success) {
      await loadRewards();
    }
    return success;
  }

  /// Chỉnh sửa voucher (Admin)
  Future<bool> editReward(RewardMilestone reward) async {
    final success = await _repository.updateReward(reward);
    if (success) {
      await loadRewards();
    }
    return success;
  }

  /// Bật / Tắt trạng thái kích hoạt hiển thị của voucher (Admin)
  Future<bool> toggleRewardActive(String rewardId, bool isActive) async {
    final success = await _repository.toggleRewardActive(rewardId, isActive);
    if (success) {
      final updated = state.rewards.map((r) {
        if (r.id == rewardId) {
          return r.copyWith(isActive: isActive);
        }
        return r;
      }).toList();
      state = state.copyWith(rewards: updated);
    }
    return success;
  }

  /// Xóa voucher (Admin)
  Future<bool> removeReward(String rewardId) async {
    final success = await _repository.deleteReward(rewardId);
    if (success) {
      state = state.copyWith(
        rewards: state.rewards.where((r) => r.id != rewardId).toList(),
      );
    }
    return success;
  }

  Future<bool> claim(String rewardId) async {
    final success = await _repository.claimReward(rewardId);
    if (success) {
      final updated = state.rewards.map((r) {
        if (r.id == rewardId) {
          return r.copyWith(isClaimed: true, claimedAt: DateTime.now());
        }
        return r;
      }).toList();
      state = state.copyWith(rewards: updated);
    }
    return success;
  }
}

final rewardProvider =
    StateNotifierProvider<RewardNotifier, RewardState>((ref) {
  final repo = ref.watch(rewardRepositoryProvider);
  return RewardNotifier(repo);
});
