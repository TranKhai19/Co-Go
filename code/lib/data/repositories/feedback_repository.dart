import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/supabase_client.dart';
import '../models/user_feedback.dart';

class FeedbackRepository {
  static const String _storageKey = 'co_go_feedbacks_cache';
  List<UserFeedback> _localFeedbacks = [];

  FeedbackRepository() {
    _initLocal();
  }

  void _initLocal() {
    _localFeedbacks = _getSeedFeedbacks();
  }

  static List<UserFeedback> _getSeedFeedbacks() {
    final now = DateTime.now();
    return [
      UserFeedback(
        id: 'DTU-89241',
        studentId: '26211234567',
        displayName: 'Nguyễn Văn An',
        category: 'Lỗi bắt Cò / GPS',
        message: 'Em đứng ở sảnh Tòa F cơ sở 120 Hoàng Minh Thảo nhưng GPS hơi giật, radar quét Cò lúc có lúc mất ạ.',
        userContactEmail: 'an.nguyen2621@dtu.edu.vn',
        adminReplyEmail: 'storkhunting@gmail.com',
        adminReply: 'Chào bạn, kỹ thuật đã nới rộng bán kính dung sai bắt Cò lên 2.5m để bù sai số GPS phòng học. Bạn thử lại nhé!',
        adminRepliedAt: now.subtract(const Duration(hours: 3)),
        status: 'replied',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      UserFeedback(
        id: 'DTU-94102',
        studentId: '25209876543',
        displayName: 'Trần Thị Mai',
        category: 'Góp ý Cò mới & Tính năng',
        message: 'Mong trường thêm nhiều Cò Boss Sử Thi vào buổi tối để tụi em ở lại thư viện săn quà ạ!',
        userContactEmail: 'maitt2520@dtu.edu.vn',
        adminReplyEmail: 'storkhunting@gmail.com',
        adminReply: null,
        adminRepliedAt: null,
        status: 'pending',
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
    ];
  }

  Future<List<UserFeedback>> fetchAllFeedbacks() async {
    // 1. Tải từ SharedPreferences local
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_storageKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson) as List;
        final list = decoded
            .map((item) => UserFeedback.fromJson(item as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          _localFeedbacks = list;
        }
      }
    } catch (e) {
      debugPrint('[FeedbackRepository] Error loading local cache: $e');
    }

    // 2. Đồng bộ từ Supabase: ưu tiên bảng user_feedbacks (cho phép sinh viên gửi qua RLS),
    // fallback sang game_settings nếu bảng chưa tạo
    final client = SupabaseService.client;
    if (client != null) {
      bool loadedFromTable = false;
      try {
        final rows = await client
            .from('user_feedbacks')
            .select()
            .order('created_at', ascending: false);
        final cloudList = (rows as List)
            .map((item) => UserFeedback.fromJson(item as Map<String, dynamic>))
            .toList();
        if (cloudList.isNotEmpty) {
          final existingIds = cloudList.map((f) => f.id).toSet();
          for (final local in _localFeedbacks) {
            if (!existingIds.contains(local.id)) {
              cloudList.add(local);
            }
          }
          _localFeedbacks = cloudList;
          _persistToLocal(_localFeedbacks);
          loadedFromTable = true;
        }
      } catch (e) {
        debugPrint('[FeedbackRepository] user_feedbacks table fetch fallback: $e');
      }

      if (!loadedFromTable) {
        try {
          final row = await client
              .from('game_settings')
              .select()
              .eq('key', 'user_feedbacks')
              .maybeSingle();

          if (row != null && row['value'] != null) {
            final dynamic val = row['value'];
            List<dynamic>? listData;
            if (val is List) {
              listData = val;
            } else if (val is String) {
              listData = jsonDecode(val) as List?;
            }

            if (listData != null && listData.isNotEmpty) {
              final cloudList = listData
                  .map((item) => UserFeedback.fromJson(item as Map<String, dynamic>))
                  .toList();

              final existingIds = cloudList.map((f) => f.id).toSet();
              for (final local in _localFeedbacks) {
                if (!existingIds.contains(local.id)) {
                  cloudList.add(local);
                }
              }
              _localFeedbacks = cloudList;
              _persistToLocal(_localFeedbacks);
            }
          }
        } catch (e) {
          debugPrint('[FeedbackRepository] Fetch from Supabase error: $e');
        }
      }
    }

    _localFeedbacks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _localFeedbacks;
  }

  Future<UserFeedback> submitFeedback({
    required String studentId,
    required String displayName,
    required String category,
    required String message,
    required String userContactEmail,
    String adminReplyEmail = 'storkhunting@gmail.com',
    String? userId,
  }) async {
    final now = DateTime.now();
    final ticketId = 'DTU-${now.millisecondsSinceEpoch % 100000}';

    final newFeedback = UserFeedback(
      id: ticketId,
      userId: userId,
      studentId: studentId,
      displayName: displayName,
      category: category,
      message: message,
      userContactEmail: userContactEmail,
      adminReplyEmail: adminReplyEmail,
      status: 'pending',
      createdAt: now,
    );

    _localFeedbacks.insert(0, newFeedback);
    await _persistToLocal(_localFeedbacks);

    // Gửi trực tiếp vào bảng user_feedbacks (sinh viên có quyền INSERT qua RLS)
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('user_feedbacks').insert(newFeedback.toJson());
      } catch (e) {
        debugPrint('[FeedbackRepository] Insert user_feedbacks fallback: $e');
        await _syncToSupabase(_localFeedbacks);
      }
    }

    return newFeedback;
  }

  Future<void> adminReplyFeedback({
    required String feedbackId,
    required String replyMessage,
    required String adminReplyEmail,
  }) async {
    final now = DateTime.now();
    _localFeedbacks = _localFeedbacks.map((f) {
      if (f.id == feedbackId) {
        return f.copyWith(
          adminReply: replyMessage,
          adminReplyEmail: adminReplyEmail,
          adminRepliedAt: now,
          status: 'replied',
        );
      }
      return f;
    }).toList();

    await _persistToLocal(_localFeedbacks);
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('user_feedbacks').update({
          'admin_reply': replyMessage,
          'admin_reply_email': adminReplyEmail,
          'admin_replied_at': now.toIso8601String(),
          'status': 'replied',
        }).eq('id', feedbackId);
      } catch (e) {
        debugPrint('[FeedbackRepository] Update user_feedbacks fallback: $e');
      }
    }
    await _syncToSupabase(_localFeedbacks);
  }

  Future<void> _persistToLocal(List<UserFeedback> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(list.map((f) => f.toJson()).toList());
      await prefs.setString(_storageKey, jsonStr);
    } catch (_) {}
  }

  Future<void> _syncToSupabase(List<UserFeedback> list) async {
    final client = SupabaseService.client;
    if (client == null) return;
    try {
      await client.from('game_settings').upsert({
        'key': 'user_feedbacks',
        'value': list.map((f) => f.toJson()).toList(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      debugPrint('[FeedbackRepository] Synced ${list.length} feedbacks to Supabase.');
    } catch (e) {
      debugPrint('[FeedbackRepository] Error syncing feedbacks to Supabase: $e');
    }
  }
}

