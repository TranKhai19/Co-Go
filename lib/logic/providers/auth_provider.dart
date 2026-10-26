import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/supabase_client.dart';
import '../../data/models/profile.dart';

class AuthState {
  final UserProfile profile;
  final bool isLoading;

  const AuthState({
    required this.profile,
    this.isLoading = false,
  });

  AuthState copyWith({
    UserProfile? profile,
    bool? isLoading,
  }) {
    return AuthState(
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier()
      : super(AuthState(
          profile: UserProfile.mockDTUStudent(),
        )) {
    _initAuthListener();
    _loadProfile();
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
          state = state.copyWith(
            profile: UserProfile.fromJson(response),
          );
        } else {
          // Fallback: Trích xuất trực tiếp từ Google OAuth metadata nếu chưa có record trong bảng
          final email = user.email ?? '';
          final meta = user.userMetadata ?? {};
          final fullName = meta['full_name'] as String? ??
              meta['name'] as String? ??
              (email.isNotEmpty ? email.split('@').first : 'Sinh viên DTU');
          final studentId = meta['student_id'] as String? ??
              (email.contains('@') ? email.split('@').first : 'DTU-SV');

          state = state.copyWith(
            profile: UserProfile(
              id: userId,
              studentId: studentId,
              fullName: fullName,
              totalCatches: 0,
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (_) {}
    }
  }

  Future<void> reloadProfile() => _loadProfile();

  void incrementCatchCount() {
    final updatedProfile = state.profile.copyWith(
      totalCatches: state.profile.totalCatches + 1,
    );
    state = state.copyWith(profile: updatedProfile);
  }

  Future<void> signOut() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.auth.signOut();
      } catch (_) {}
    }
    state = AuthState(profile: UserProfile.mockDTUStudent());
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
