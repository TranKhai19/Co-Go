import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/supabase_client.dart';
import '../models/reward.dart';

class RewardRepository {
  static const String _storageKey = 'co_go_rewards_cache';
  List<RewardMilestone> _localRewards = RewardMilestone.defaultSeedRewards();
  bool _isCacheLoaded = false;

  RewardRepository() {
    _loadFromCache();
  }

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_storageKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson) as List<dynamic>;
        final list = decoded
            .map((item) => RewardMilestone.fromJson(item as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          _localRewards = list;
          _isCacheLoaded = true;
          debugPrint('[RewardRepository] Loaded ${list.length} rewards from local cache.');
        }
      }
    } catch (e) {
      debugPrint('[RewardRepository] Error reading local cache: $e');
    }
  }

  Future<void> _saveToCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_localRewards.map((r) => r.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('[RewardRepository] Error saving local cache: $e');
    }
  }

  /// Fetch rewards list from Supabase or fallback to cache, enriched with user's claimed status
  Future<List<RewardMilestone>> fetchRewards({String? userId}) async {
    if (!_isCacheLoaded) {
      await _loadFromCache();
    }

    final client = SupabaseService.client;
    final currentUid = userId ?? client?.auth.currentUser?.id;
    final userClaimedIds = <String>{};

    // Đọc các voucher đã nhận từ SharedPreferences của người dùng
    if (currentUid != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final localList = prefs.getStringList('claimed_rewards_$currentUid') ?? [];
        userClaimedIds.addAll(localList);
      } catch (_) {}
    }

    List<RewardMilestone> baseRewards = _localRewards;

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
          _isCacheLoaded = true;
          await _saveToCache();
          baseRewards = list;
        }
      } catch (e) {
        debugPrint('[RewardRepository] Supabase rewards fetch error: $e');
      }

      // Đọc từ bảng user_rewards trong Supabase
      if (currentUid != null) {
        try {
          final claimedRes = await client
              .from('user_rewards')
              .select('reward_id')
              .eq('user_id', currentUid);

          for (final r in claimedRes) {
            final rid = r['reward_id']?.toString();
            if (rid != null) userClaimedIds.add(rid);
          }
        } catch (_) {}
      }
    }

    return baseRewards.map((r) {
      final isUserClaimed = userClaimedIds.contains(r.id);
      return r.copyWith(isClaimed: isUserClaimed);
    }).toList();
  }

  /// Thêm voucher/phần thưởng mới (Admin)
  Future<bool> createReward(RewardMilestone reward) async {
    final client = SupabaseService.client;
    RewardMilestone savedReward = reward;
    if (client != null) {
      try {
        final uuidRegex = RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        );
        final payload = <String, dynamic>{
          if (uuidRegex.hasMatch(reward.id)) 'id': reward.id,
          'title': reward.title,
          'description': reward.description,
          'required_catches': reward.requiredCatches,
          'voucher_code': reward.voucherCode,
          'category': reward.category,
          'is_claimed': reward.isClaimed,
          'is_active': reward.isActive,
        };
        final inserted = await client.from('rewards').insert(payload).select('id').maybeSingle();
        if (inserted != null && inserted['id'] != null) {
          savedReward = RewardMilestone(
            id: inserted['id'].toString(),
            title: reward.title,
            description: reward.description,
            requiredCatches: reward.requiredCatches,
            voucherCode: reward.voucherCode,
            category: reward.category,
            isClaimed: reward.isClaimed,
            isActive: reward.isActive,
            claimedBy: reward.claimedBy,
            claimedAt: reward.claimedAt,
          );
        }
      } catch (e) {
        debugPrint('[RewardRepository] Supabase create reward error: $e');
      }
    }
    _localRewards.removeWhere((r) => r.id == savedReward.id || r.id == reward.id);
    _localRewards.add(savedReward);
    await _saveToCache();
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
          'is_active': reward.isActive,
        }).eq('id', reward.id);
      } catch (e) {
        debugPrint('[RewardRepository] Supabase update reward error: $e');
      }
    }
    final index = _localRewards.indexWhere((r) => r.id == reward.id);
    if (index != -1) {
      _localRewards[index] = reward;
    } else {
      _localRewards.add(reward);
    }
    await _saveToCache();
    return true;
  }

  /// Bật / Tắt kích hoạt xuất hiện của voucher (Admin)
  Future<bool> toggleRewardActive(String rewardId, bool isActive) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('rewards').update({
          'is_active': isActive,
        }).eq('id', rewardId);
      } catch (e) {
        debugPrint('[RewardRepository] Supabase toggle active error: $e');
      }
    }

    final index = _localRewards.indexWhere((r) => r.id == rewardId);
    if (index != -1) {
      _localRewards[index] = _localRewards[index].copyWith(isActive: isActive);
      await _saveToCache();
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
    await _saveToCache();
    return true;
  }

  /// Mark reward as claimed by a specific user
  Future<bool> claimReward(String rewardId, {String? userId}) async {
    final client = SupabaseService.client;
    final currentUid = userId ?? client?.auth.currentUser?.id;

    if (currentUid != null) {
      // 1. Lưu local cache theo user
      try {
        final prefs = await SharedPreferences.getInstance();
        final key = 'claimed_rewards_$currentUid';
        final list = (prefs.getStringList(key) ?? []).toSet();
        list.add(rewardId);
        await prefs.setStringList(key, list.toList());
      } catch (_) {}

      // 2. Lưu vào Supabase bảng user_rewards
      if (client != null) {
        try {
          await client.from('user_rewards').upsert({
            'user_id': currentUid,
            'reward_id': rewardId,
            'claimed_at': DateTime.now().toIso8601String(),
          });
        } catch (e) {
          debugPrint('[RewardRepository] Supabase user_rewards claim error: $e');
        }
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

    await _saveToCache();
    return true;
  }
}
