import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';

class PlayerPresencePoint {
  final String userId;
  final double lat;
  final double lng;
  final String campusId;
  final DateTime lastSeen;

  const PlayerPresencePoint({
    required this.userId,
    required this.lat,
    required this.lng,
    required this.campusId,
    required this.lastSeen,
  });
}

class OnlinePresenceState {
  final int count;
  final int quangTrungCount;
  final int hoangMinhThaoCount;
  final List<PlayerPresencePoint> onlinePlayers;
  final bool isConnected;

  const OnlinePresenceState({
    this.count = 1,
    this.quangTrungCount = 1,
    this.hoangMinhThaoCount = 0,
    this.onlinePlayers = const [],
    this.isConnected = false,
  });

  OnlinePresenceState copyWith({
    int? count,
    int? quangTrungCount,
    int? hoangMinhThaoCount,
    List<PlayerPresencePoint>? onlinePlayers,
    bool? isConnected,
  }) {
    return OnlinePresenceState(
      count: count ?? this.count,
      quangTrungCount: quangTrungCount ?? this.quangTrungCount,
      hoangMinhThaoCount: hoangMinhThaoCount ?? this.hoangMinhThaoCount,
      onlinePlayers: onlinePlayers ?? this.onlinePlayers,
      isConnected: isConnected ?? this.isConnected,
    );
  }
}

class OnlinePresenceNotifier extends StateNotifier<OnlinePresenceState> {
  RealtimeChannel? _presenceChannel;
  final String _clientId = 'client-${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(9999)}';
  double? _lastLat;
  double? _lastLng;
  String? _lastCampusId;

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
        int qtCount = 0;
        int hmtCount = 0;
        final players = <PlayerPresencePoint>[];

        for (final s in stateList) {
          total += s.presences.length;
          for (final p in s.presences) {
            final payload = p.payload;
            final userId = payload['user_id']?.toString() ?? s.key;
            final lat = (payload['lat'] as num?)?.toDouble();
            final lng = (payload['lng'] as num?)?.toDouble();
            final campus = payload['campus_id']?.toString() ??
                (lat != null && lat > 16.07 ? 'quang_trung' : '120_hoang_minh_thao');

            if (campus == 'quang_trung') {
              qtCount++;
            } else {
              hmtCount++;
            }

            if (lat != null && lng != null) {
              players.add(PlayerPresencePoint(
                userId: userId,
                lat: lat,
                lng: lng,
                campusId: campus,
                lastSeen: DateTime.now(),
              ));
            }
          }
        }

        // Luôn có ít nhất 1 người (chính người đang xem ứng dụng)
        final effectiveCount = total > 0 ? total : 1;
        if (qtCount == 0 && hmtCount == 0) {
          if (_lastCampusId == 'quang_trung') {
            qtCount = 1;
          } else {
            hmtCount = 1;
          }
        }

        // Nếu người dùng hiện tại có tọa độ nhưng chưa xuất hiện trong presenceState
        final currentUserId = client.auth.currentSession?.user.id ?? _clientId;
        if (_lastLat != null && _lastLng != null && !players.any((p) => p.userId == currentUserId)) {
          players.add(PlayerPresencePoint(
            userId: currentUserId,
            lat: _lastLat!,
            lng: _lastLng!,
            campusId: _lastCampusId ?? (_lastLat! > 16.07 ? 'quang_trung' : '120_hoang_minh_thao'),
            lastSeen: DateTime.now(),
          ));
        }

        state = state.copyWith(
          count: effectiveCount,
          quangTrungCount: qtCount > 0 ? qtCount : (effectiveCount > 1 ? effectiveCount ~/ 2 : 1),
          hoangMinhThaoCount: hmtCount > 0 ? hmtCount : (effectiveCount > 1 ? effectiveCount - (effectiveCount ~/ 2) : 0),
          onlinePlayers: players,
          isConnected: true,
        );
        debugPrint('[OnlinePresence] CCU: $effectiveCount (QT: $qtCount, HMT: $hmtCount, Players with GPS: ${players.length})');
      }

      _presenceChannel?.onPresenceSync((_) => updateCount());
      _presenceChannel?.onPresenceJoin((_) => updateCount());
      _presenceChannel?.onPresenceLeave((_) => updateCount());

      _presenceChannel?.subscribe((status, [error]) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          final session = client.auth.currentSession;
          final userId = session?.user.id ?? _clientId;
          final trackData = <String, dynamic>{
            'online_at': DateTime.now().toIso8601String(),
            'user_id': userId,
          };
          if (_lastLat != null && _lastLng != null) {
            trackData['lat'] = _lastLat;
            trackData['lng'] = _lastLng;
            trackData['campus_id'] = _lastCampusId ?? (_lastLat! > 16.07 ? 'quang_trung' : '120_hoang_minh_thao');
          }
          await _presenceChannel?.track(trackData);
          updateCount();
        }
      });
    } catch (e) {
      debugPrint('[OnlinePresence] Lỗi thiết lập presence: $e');
      state = const OnlinePresenceState(count: 1, isConnected: false);
    }
  }

  /// Cập nhật vị trí người chơi lên Presence Channel cho Bản đồ nhiệt (Player Heatmap)
  Future<void> updateLocation(double lat, double lng, String campusId) async {
    _lastLat = lat;
    _lastLng = lng;
    _lastCampusId = campusId;

    final client = SupabaseService.client;
    if (client == null || _presenceChannel == null) {
      // Mock presence point locally for demo
      final currentUserId = _clientId;
      final existing = state.onlinePlayers.where((p) => p.userId != currentUserId).toList();
      existing.add(PlayerPresencePoint(
        userId: currentUserId,
        lat: lat,
        lng: lng,
        campusId: campusId,
        lastSeen: DateTime.now(),
      ));
      state = state.copyWith(onlinePlayers: existing);
      return;
    }

    try {
      final session = client.auth.currentSession;
      final userId = session?.user.id ?? _clientId;
      await _presenceChannel?.track({
        'online_at': DateTime.now().toIso8601String(),
        'user_id': userId,
        'lat': lat,
        'lng': lng,
        'campus_id': campusId,
      });
    } catch (e) {
      debugPrint('[OnlinePresence] Lỗi cập nhật vị trí presence: $e');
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
