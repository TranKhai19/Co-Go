import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/supabase_client.dart';

class HappyHourState {
  final bool isHappyHour;
  final String overrideMode; // 'auto', 'force_on', 'force_off'
  final String statusText;
  final String timeRemainingText;

  const HappyHourState({
    required this.isHappyHour,
    this.overrideMode = 'auto',
    this.statusText = '',
    this.timeRemainingText = '',
  });

  HappyHourState copyWith({
    bool? isHappyHour,
    String? overrideMode,
    String? statusText,
    String? timeRemainingText,
  }) {
    return HappyHourState(
      isHappyHour: isHappyHour ?? this.isHappyHour,
      overrideMode: overrideMode ?? this.overrideMode,
      statusText: statusText ?? this.statusText,
      timeRemainingText: timeRemainingText ?? this.timeRemainingText,
    );
  }
}

class HappyHourManager {
  static bool isCurrentHappyHour = false;
}

class HappyHourNotifier extends StateNotifier<HappyHourState> {
  Timer? _timer;

  HappyHourNotifier()
      : super(const HappyHourState(isHappyHour: false, overrideMode: 'auto')) {
    _init();
  }

  Future<void> _init() async {
    String mode = 'auto';
    try {
      final prefs = await SharedPreferences.getInstance();
      mode = prefs.getString('happy_hour_override_mode') ?? 'auto';
    } catch (_) {}

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('game_settings')
            .select()
            .eq('key', 'happy_hour_override')
            .maybeSingle();
        if (row != null && row['value'] != null) {
          mode = row['value'].toString();
        }
      } catch (_) {}
    }

    _evaluateState(mode);

    // Kiểm tra định kỳ mỗi 15 giây
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      _evaluateState(state.overrideMode);
    });
  }

  /// Kiểm tra khung giờ vàng tự động theo quy định DTU:
  /// Khung 1: 12:00 - 13:00 (Buổi trưa)
  /// Khung 2: 16:00 - 17:00 (Buổi chiều tan trường)
  static bool isScheduledHappyHour(DateTime now) {
    final hour = now.hour;
    return hour == 12 || hour == 16;
  }

  void _evaluateState(String overrideMode) {
    final now = DateTime.now();
    final isScheduled = isScheduledHappyHour(now);

    bool active = false;
    if (overrideMode == 'force_on') {
      active = true;
    } else if (overrideMode == 'force_off') {
      active = false;
    } else {
      active = isScheduled;
    }

    HappyHourManager.isCurrentHappyHour = active;

    String status = '';
    String remaining = '';

    if (active) {
      if (overrideMode == 'force_on') {
        status = '⚡ Giờ Vàng đang BẬT cưỡng bức (Admin Override)';
        remaining = 'Đang kích hoạt bởi Admin';
      } else {
        final currentEndHour = now.hour == 12 ? 13 : 17;
        final endMinute = 60 - now.minute;
        status = '⚡ GIỜ VÀNG SĂN CÒ SỬ THI (${now.hour}:00 - $currentEndHour:00)';
        remaining = 'Còn $endMinute phút';
      }
    } else {
      if (overrideMode == 'force_off') {
        status = 'Giờ Vàng đang TẮT cưỡng bức bởi Admin';
        remaining = 'Tắt thủ công';
      } else {
        if (now.hour < 12) {
          final mins = (12 - now.hour) * 60 - now.minute;
          status = 'Chờ Giờ Vàng tiếp theo lúc 12:00';
          remaining = 'Còn ${mins ~/ 60}h ${mins % 60}p';
        } else if (now.hour < 16) {
          final mins = (16 - now.hour) * 60 - now.minute;
          status = 'Chờ Giờ Vàng chiều lúc 16:00';
          remaining = 'Còn ${mins ~/ 60}h ${mins % 60}p';
        } else {
          status = 'Giờ Vàng hôm nay đã kết thúc';
          remaining = 'Hẹn gặp 12:00 ngày mai';
        }
      }
    }

    state = state.copyWith(
      isHappyHour: active,
      overrideMode: overrideMode,
      statusText: status,
      timeRemainingText: remaining,
    );
  }

  Future<void> setOverrideMode(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('happy_hour_override_mode', mode);
    } catch (_) {}

    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.from('game_settings').upsert({
          'key': 'happy_hour_override',
          'value': mode,
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (e) {
        debugPrint('[HappyHour] Lỗi lưu override mode lên Supabase: $e');
      }
    }

    _evaluateState(mode);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final happyHourProvider =
    StateNotifierProvider<HappyHourNotifier, HappyHourState>((ref) {
  return HappyHourNotifier();
});

