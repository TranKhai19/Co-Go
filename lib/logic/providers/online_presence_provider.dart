import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';

class OnlinePresenceState {
  final int count;
  final bool isConnected;

  const OnlinePresenceState({
    this.count = 1,
    this.isConnected = false,
  });

  OnlinePresenceState copyWith({
    int? count,
    bool? isConnected,
  }) {
    return OnlinePresenceState(
      count: count ?? this.count,
      isConnected: isConnected ?? this.isConnected,
    );
  }
}

class OnlinePresenceNotifier extends StateNotifier<OnlinePresenceState> {
  RealtimeChannel? _presenceChannel;
  final String _clientId = 'client-${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(9999)}';

  OnlinePresenceNotifier() : super(const OnlinePresenceState()) {
    initPresence();
  }

  void initPresence() {
    final client = SupabaseService.client;
    if (client == null) {
      // Standalone/offline mode: Ít nhất 1 người online (chính người dùng)
      state = const OnlinePresenceState(count: 1, isConnected: false);
      return;
    }

    try {
      _presenceChannel = client.channel(
        'cogo_online_lobby',
        opts: const RealtimeChannelConfig(key: 'user'),
      );

      void updateCount() {
        final stateList = _presenceChannel?.presenceState() ?? [];
        int total = 0;
        for (final s in stateList) {
          total += s.presences.length;
        }
        // Luôn có ít nhất 1 người (chính người đang xem ứng dụng)
        final effectiveCount = total > 0 ? total : 1;
        state = state.copyWith(count: effectiveCount, isConnected: true);
        debugPrint('[OnlinePresence] Đồng bộ số người online: $effectiveCount');
      }

      _presenceChannel?.onPresenceSync((_) => updateCount());
      _presenceChannel?.onPresenceJoin((_) => updateCount());
      _presenceChannel?.onPresenceLeave((_) => updateCount());

      _presenceChannel?.subscribe((status, [error]) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          final session = client.auth.currentSession;
          final userId = session?.user.id ?? _clientId;
          await _presenceChannel?.track({
            'online_at': DateTime.now().toIso8601String(),
            'user_id': userId,
          });
          updateCount();
        }
      });
    } catch (e) {
      debugPrint('[OnlinePresence] Lỗi thiết lập presence: $e');
      state = const OnlinePresenceState(count: 1, isConnected: false);
    }
  }

  @override
  void dispose() {
    _presenceChannel?.unsubscribe();
    super.dispose();
  }
}

final onlinePresenceProvider =
    StateNotifierProvider<OnlinePresenceNotifier, OnlinePresenceState>((ref) {
  return OnlinePresenceNotifier();
});
