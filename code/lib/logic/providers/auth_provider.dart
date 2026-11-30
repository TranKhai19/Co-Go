import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../data/models/profile.dart';

/// CHỈ DUY NHẤT 2 EMAIL NÀY ĐƯỢC QUYỀN ADMIN:
const Set<String> _authorizedAdminEmails = {
  'tdk1902@gmail.com',
  'tranduykhai@dtu.edu.vn',
};

class AuthState {
  final UserProfile profile;
  final bool isLoading;
  final int dailyCatches;
  final int dailyExp;
  final DateTime lastResetDate;
  final bool isAuthorizedAdmin;

  AuthState({
    required this.profile,
    this.isLoading = false,
    this.dailyCatches = 0,
    this.dailyExp = 0,
    DateTime? lastResetDate,
    this.isAuthorizedAdmin = false,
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
    bool? isAuthorizedAdmin,
  }) {
    return AuthState(
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
      dailyCatches: dailyCatches ?? this.dailyCatches,
      dailyExp: dailyExp ?? this.dailyExp,
      lastResetDate: lastResetDate ?? this.lastResetDate,
      isAuthorizedAdmin: isAuthorizedAdmin ?? this.isAuthorizedAdmin,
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

        final email = user.email?.trim().toLowerCase() ?? '';
        final isAuthorizedAdmin = _authorizedAdminEmails.contains(email);

        if (response != null) {
          var p = UserProfile.fromJson(response);
          // Đọc cache cục bộ nếu có chỉnh sửa gần đây
          try {
            final prefs = await SharedPreferences.getInstance();
            final cachedName = prefs.getString('profile_name_$userId');
            final cachedAvatar = prefs.getString('profile_avatar_$userId');
            if (cachedName != null && cachedName.isNotEmpty) {
              p = p.copyWith(fullName: cachedName);
            }
            if (cachedAvatar != null && cachedAvatar.isNotEmpty) {
              p = p.copyWith(avatarUrl: cachedAvatar);
            }
          } catch (_) {}

          // Tuyệt đối chỉ cấp role 'admin' nếu thuộc 2 email quản trị được chỉ định
          final effectiveRole = isAuthorizedAdmin ? 'admin' : 'user';
          p = p.copyWith(role: effectiveRole);
          state = state.copyWith(
            profile: p,
            isAuthorizedAdmin: isAuthorizedAdmin,
          );
        } else {
          // Fallback: Trích xuất trực tiếp từ Google OAuth metadata nếu chưa có record trong bảng
          final meta = user.userMetadata ?? {};
          final fullName = meta['full_name'] as String? ??
              meta['name'] as String? ??
              (email.isNotEmpty ? email.split('@').first : 'Sinh viên DTU');
          final studentId = meta['student_id'] as String? ??
              (email.contains('@') ? email.split('@').first : 'DTU-SV');

          var p = UserProfile(
            id: userId,
            studentId: studentId,
            fullName: fullName,
            totalCatches: 0,
            role: isAuthorizedAdmin ? 'admin' : 'user',
            createdAt: DateTime.now(),
          );

          try {
            final prefs = await SharedPreferences.getInstance();
            final cachedName = prefs.getString('profile_name_$userId');
            final cachedAvatar = prefs.getString('profile_avatar_$userId');
            if (cachedName != null && cachedName.isNotEmpty) {
              p = p.copyWith(fullName: cachedName);
            }
            if (cachedAvatar != null && cachedAvatar.isNotEmpty) {
              p = p.copyWith(avatarUrl: cachedAvatar);
            }
          } catch (_) {}

          state = state.copyWith(
            profile: p,
            isAuthorizedAdmin: isAuthorizedAdmin,
          );
        }
      } catch (_) {}
    }
  }

  /// Cập nhật tên hiển thị và avatar (Lưu cả Supabase lẫn SharedPreferences)
  Future<bool> updateProfile({String? fullName, String? avatarUrl}) async {
    final cleanName = fullName?.trim();
    final newName = (cleanName != null && cleanName.isNotEmpty) ? cleanName : state.profile.fullName;
    final newAvatar = (avatarUrl != null && avatarUrl.isNotEmpty) ? avatarUrl : state.profile.avatarUrl;

    final updatedProfile = state.profile.copyWith(
      fullName: newName,
      avatarUrl: newAvatar,
    );

    state = state.copyWith(profile: updatedProfile);

    // 1. Lưu ngay vào SharedPreferences của thiết bị
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profile_name_${state.profile.id}', newName);
      await prefs.setString('profile_avatar_${state.profile.id}', newAvatar);
    } catch (_) {}

    // 2. Đồng bộ lên máy chủ Supabase
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      try {
        await client.from('profiles').update({
          'full_name': newName,
          'avatar_url': newAvatar,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', user.id);
        debugPrint('[AuthNotifier] Đã lưu thông tin mới: name=$newName, avatar=$newAvatar');
      } catch (e) {
        debugPrint('[AuthNotifier] Lỗi lưu Supabase: $e');
      }
    }
    return true;
  }

  Future<void> reloadProfile() => _loadProfile();

  /// Chỉ cho phép 2 email quản trị viên (hoặc tài khoản đã được xác thực Admin) chuyển đổi góc nhìn
  void toggleAdminRole() {
    final client = SupabaseService.client;
    final email = client?.auth.currentUser?.email?.trim().toLowerCase() ?? '';
    final isAllowed = state.isAuthorizedAdmin ||
        _authorizedAdminEmails.contains(email) ||
        state.profile.isAdmin;

    if (!isAllowed) {
      // Người dùng khác không được phép kích hoạt admin
      return;
    }

    final newRole = state.profile.isAdmin ? 'user' : 'admin';
    state = state.copyWith(
      profile: state.profile.copyWith(role: newRole),
      isAuthorizedAdmin: true,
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
