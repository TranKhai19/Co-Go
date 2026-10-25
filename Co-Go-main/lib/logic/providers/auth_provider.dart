import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final client = SupabaseService.client;
    if (client != null && client.auth.currentUser != null) {
      try {
        final userId = client.auth.currentUser!.id;
        final response = await client
            .from('profiles')
            .select()
            .eq('id', userId)
            .maybeSingle();

        if (response != null) {
          state = state.copyWith(
            profile: UserProfile.fromJson(response),
          );
        }
      } catch (_) {}
    }
  }

  void incrementCatchCount() {
    final updatedProfile = state.profile.copyWith(
      totalCatches: state.profile.totalCatches + 1,
    );
    state = state.copyWith(profile: updatedProfile);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
