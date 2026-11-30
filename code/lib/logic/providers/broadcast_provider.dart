import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';

class BroadcastMessage {
  final String id;
  final String title;
  final String message;
  final String type; // 'urgent' (đỏ), 'event' (vàng/cam), 'info' (xanh dương)
  final String campusId; // 'all' or specific campus
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool isDismissed;

  const BroadcastMessage({
    required this.id,
    required this.title,
    required this.message,
    this.type = 'urgent',
    this.campusId = 'all',
    required this.createdAt,
    required this.expiresAt,
    this.isDismissed = false,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  BroadcastMessage copyWith({
    String? id,
    String? title,
    String? message,
    String? type,
    String? campusId,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? isDismissed,
  }) {
    return BroadcastMessage(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      campusId: campusId ?? this.campusId,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isDismissed: isDismissed ?? this.isDismissed,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'message': message,
        'type': type,
        'campus_id': campusId,
        'created_at': createdAt.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
      };

  factory BroadcastMessage.fromJson(Map<String, dynamic> json) {
    return BroadcastMessage(
      id: json['id'] as String? ?? 'bm-${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Thông Báo Toàn Trường',
      message: json['message'] as String? ?? '',
      type: json['type'] as String? ?? 'urgent',
      campusId: json['campus_id'] as String? ?? 'all',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'] as String) ??
              DateTime.now().add(const Duration(minutes: 30))
          : DateTime.now().add(const Duration(minutes: 30)),
    );
  }
}

class BroadcastState {
  final BroadcastMessage? activeMessage;

  const BroadcastState({this.activeMessage});

  bool get hasActiveBanner =>
      activeMessage != null &&
      !activeMessage!.isDismissed &&
      !activeMessage!.isExpired;
}

class BroadcastNotifier extends StateNotifier<BroadcastState> {
  RealtimeChannel? _channel;
  String? _locallyDismissedId;

  BroadcastNotifier() : super(const BroadcastState()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _locallyDismissedId = prefs.getString('cogo_dismissed_broadcast_id');
    } catch (_) {}

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('game_settings')
            .select()
            .eq('key', 'active_broadcast')
            .maybeSingle();

        if (row != null && row['value'] != null) {
          final dynamic val = row['value'];
          Map<String, dynamic>? data;
          if (val is Map<String, dynamic>) {
            data = val;
          } else if (val is String) {
            data = jsonDecode(val) as Map<String, dynamic>?;
          }

          if (data != null) {
            final msg = BroadcastMessage.fromJson(data);
            if (!msg.isExpired && msg.id != _locallyDismissedId) {
              state = BroadcastState(activeMessage: msg);
            }
          }
        }
      } catch (e) {
        debugPrint('[BroadcastProvider] Fetch active broadcast error: $e');
      }

      // Đăng ký Supabase Realtime Channel
      try {
        _channel = client.channel('cogo_broadcast_channel');
        _channel?.onBroadcast(
          event: 'announcement',
          callback: (payload) {
            try {
              final raw = payload['payload'] ?? payload;
              if (raw is Map<String, dynamic>) {
                final msg = BroadcastMessage.fromJson(raw);
                if (!msg.isExpired) {
                  state = BroadcastState(activeMessage: msg);
                }
              }
            } catch (e) {
              debugPrint('[BroadcastProvider] Error decoding payload: $e');
            }
          },
        );

        _channel?.onBroadcast(
          event: 'clear_announcement',
          callback: (_) {
            state = const BroadcastState(activeMessage: null);
          },
        );

        _channel?.subscribe();
      } catch (e) {
        debugPrint('[BroadcastProvider] Realtime channel setup error: $e');
      }
    }
  }

  /// Admin phát thông báo khẩn cấp toàn trường
  Future<void> publishBroadcast({
    required String title,
    required String message,
    String type = 'urgent',
    String campusId = 'all',
    int durationMinutes = 30,
  }) async {
    final now = DateTime.now();
    final expires = now.add(Duration(minutes: durationMinutes));
    final msg = BroadcastMessage(
      id: 'bc-${now.millisecondsSinceEpoch}',
      title: title,
      message: message,
      type: type,
      campusId: campusId,
      createdAt: now,
      expiresAt: expires,
    );

    state = BroadcastState(activeMessage: msg);

    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('game_settings').upsert({
          'key': 'active_broadcast',
          'value': msg.toJson(),
          'updated_at': now.toIso8601String(),
        });

        await _channel?.sendBroadcastMessage(
          event: 'announcement',
          payload: msg.toJson(),
        );
      } catch (e) {
        debugPrint('[BroadcastProvider] Error publishing broadcast: $e');
      }
    }
  }

  /// Người dùng đóng banner hiện tại trên máy mình
  Future<void> dismissLocally() async {
    final cur = state.activeMessage;
    if (cur == null) return;

    _locallyDismissedId = cur.id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cogo_dismissed_broadcast_id', cur.id);
    } catch (_) {}

    state = BroadcastState(activeMessage: cur.copyWith(isDismissed: true));
  }

  /// Admin thu hồi / tắt thông báo toàn trường
  Future<void> adminClearBroadcast() async {
    state = const BroadcastState(activeMessage: null);

    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('game_settings').delete().eq('key', 'active_broadcast');
        await _channel?.sendBroadcastMessage(
          event: 'clear_announcement',
          payload: {'cleared_at': DateTime.now().toIso8601String()},
        );
      } catch (e) {
        debugPrint('[BroadcastProvider] Error clearing broadcast: $e');
      }
    }
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}

final broadcastProvider =
    StateNotifierProvider<BroadcastNotifier, BroadcastState>((ref) {
  return BroadcastNotifier();
});

