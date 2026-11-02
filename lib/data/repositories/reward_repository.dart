import 'package:flutter/foundation.dart';
import '../../core/config/supabase_client.dart';
import '../models/reward.dart';

class RewardRepository {
  List<RewardMilestone> _localRewards = RewardMilestone.defaultSeedRewards();

  /// Fetch rewards list from Supabase or fallback
  Future<List<RewardMilestone>> fetchRewards() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final response = await client
            .from('rewards')
            .select()
            .order('required_catches', ascending: true);

        final list = (response as List)
            .map((item) => RewardMilestone.fromJson(item as Map<String, dynamic>))
            .toList();

        if (list.isNotEmpty) {
          _localRewards = list;
          return list;
        }
      } catch (e) {
        debugPrint('[RewardRepository] Supabase rewards fetch error: $e');
      }
    }
    return _localRewards;
  }

  /// Thêm voucher/phần thưởng mới (Admin)
  Future<bool> createReward(RewardMilestone reward) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('rewards').insert({
          'id': reward.id,
          'title': reward.title,
          'description': reward.description,
          'required_catches': reward.requiredCatches,
          'voucher_code': reward.voucherCode,
          'category': reward.category,
          'is_claimed': false,
        });
      } catch (e) {
        debugPrint('[RewardRepository] Supabase create reward error: $e');
      }
    }
    _localRewards.add(reward);
    return true;
  }

  /// Cập nhật thông tin voucher (Admin)
  Future<bool> updateReward(RewardMilestone reward) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('rewards').update({
          'title': reward.title,
          'description': reward.description,
          'required_catches': reward.requiredCatches,
          'voucher_code': reward.voucherCode,
          'category': reward.category,
          'is_claimed': reward.isClaimed,
        }).eq('id', reward.id);
      } catch (e) {
        debugPrint('[RewardRepository] Supabase update reward error: $e');
      }
    }
    final index = _localRewards.indexWhere((r) => r.id == reward.id);
    if (index != -1) {
      _localRewards[index] = reward;
    }
    return true;
  }

  /// Xóa voucher (Admin)
  Future<bool> deleteReward(String rewardId) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('rewards').delete().eq('id', rewardId);
      } catch (e) {
        debugPrint('[RewardRepository] Supabase delete reward error: $e');
      }
    }
    _localRewards.removeWhere((r) => r.id == rewardId);
    return true;
  }

  /// Mark reward as claimed
  Future<bool> claimReward(String rewardId) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('rewards').update({
          'is_claimed': true,
          'claimed_at': DateTime.now().toIso8601String(),
        }).eq('id', rewardId);
      } catch (e) {
        debugPrint('[RewardRepository] Supabase claim update error: $e');
      }
    }

    _localRewards = _localRewards.map((r) {
      if (r.id == rewardId) {
        return r.copyWith(
          isClaimed: true,
          claimedAt: DateTime.now(),
        );
      }
      return r;
    }).toList();

    return true;
  }
}
