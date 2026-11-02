import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../data/models/profile.dart';

class AuthState {
  final UserProfile profile;
  final bool isLoading;
  final int dailyCatches;
  final int dailyExp;
  final DateTime lastResetDate;

  AuthState({
    required this.profile,
    this.isLoading = false,
    this.dailyCatches = 0,
    this.dailyExp = 0,
    DateTime? lastResetDate,
  }) : lastResetDate = lastResetDate ?? DateTime.now();

  bool get isDailyCatchCapped => dailyCatches >= AppConfig.dailyCatchCap;
  bool get isDailyExpCapped => dailyExp >= AppConfig.dailyExpCap;
  int get remainingCatchesToday => (AppConfig.dailyCatchCap - dailyCatches).clamp(0, AppConfig.dailyCatchCap);
  int get remainingExpToday => (AppConfig.dailyExpCap - dailyExp).clamp(0, AppConfig.dailyExpCap);

  AuthState copyWith({
    UserProfile? profile,
    bool? isLoading,
    int? dailyCatches,
    int? dailyExp,
    DateTime? lastResetDate,
  }) {
    return AuthState(
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
      dailyCatches: dailyCatches ?? this.dailyCatches,
      dailyExp: dailyExp ?? this.dailyExp,
      lastResetDate: lastResetDate ?? this.lastResetDate,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier()
      : super(AuthState(
          profile: UserProfile.mockDTUStudent(),
          lastResetDate: DateTime.now(),
        )) {
    _initAuthListener();
    _loadProfile();
  }

  void _checkAndResetDaily() {
    final now = DateTime.now();
    final last = state.lastResetDate;
    if (now.year != last.year || now.month != last.month || now.day != last.day) {
      state = state.copyWith(
        dailyCatches: 0,
        dailyExp: 0,
        lastResetDate: now,
      );
    }
  }

  void _initAuthListener() {
    SupabaseService.client?.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      if (data.session != null) {
        _loadProfile();
      } else if (event == AuthChangeEvent.signedOut) {
        state = AuthState(profile: UserProfile.mockDTUStudent());
      }
    });
  }

  Future<void> _loadProfile() async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      try {
        final userId = user.id;
        final response = await client
            .from('profiles')
            .select()
            .eq('id', userId)
            .maybeSingle();

        if (response != null) {
          var p = UserProfile.fromJson(response);
          final email = user.email?.toLowerCase() ?? '';
          if (email == 'tdk1902@gmail.com' || email.contains('admin')) {
            p = p.copyWith(role: 'admin');
          }
          state = state.copyWith(profile: p);
        } else {
          // Fallback: Trích xuất trực tiếp từ Google OAuth metadata nếu chưa có record trong bảng
          final email = user.email ?? '';
          final meta = user.userMetadata ?? {};
          final fullName = meta['full_name'] as String? ??
              meta['name'] as String? ??
              (email.isNotEmpty ? email.split('@').first : 'Sinh viên DTU');
          final studentId = meta['student_id'] as String? ??
              (email.contains('@') ? email.split('@').first : 'DTU-SV');
          final isMasterAdmin =
              email.toLowerCase() == 'tdk1902@gmail.com' || email.toLowerCase().contains('admin');

          state = state.copyWith(
            profile: UserProfile(
              id: userId,
              studentId: studentId,
              fullName: fullName,
              totalCatches: 0,
              role: isMasterAdmin ? 'admin' : 'user',
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (_) {}
    }
  }

  Future<void> reloadProfile() => _loadProfile();

  /// Hỗ trợ Admin chuyển đổi kiểm thử vai trò
  void toggleAdminRole() {
    final newRole = state.profile.isAdmin ? 'user' : 'admin';
    state = state.copyWith(
      profile: state.profile.copyWith(role: newRole),
    );
  }

  void recordCatchSuccess(int expEarned) {
    _checkAndResetDaily();
    final newTotal = state.profile.totalCatches + 1;
    final updatedProfile = state.profile.copyWith(
      totalCatches: newTotal,
    );
    state = state.copyWith(
      profile: updatedProfile,
      dailyCatches: state.dailyCatches + 1,
      dailyExp: state.dailyExp + expEarned,
    );

    // Đồng bộ total_catches lên bảng profiles trong Supabase
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      client.from('profiles').update({
        'total_catches': newTotal,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', user.id).then((_) {
        debugPrint('[AuthNotifier] Đã đồng bộ profiles.total_catches = $newTotal');
      }).catchError((err) {
        debugPrint('[AuthNotifier] Lỗi đồng bộ profiles: $err');
      });
    }
  }

  void incrementCatchCount() => recordCatchSuccess(10);

  Future<void> signOut() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.auth.signOut();
      } catch (_) {}
    }
    state = AuthState(
      profile: UserProfile.mockDTUStudent(),
      lastResetDate: DateTime.now(),
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
