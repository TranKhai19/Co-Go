import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/user_feedback.dart';
import '../../data/repositories/feedback_repository.dart';

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  return FeedbackRepository();
});

class FeedbackState {
  final List<UserFeedback> feedbacks;
  final bool isLoading;
  final String? error;

  const FeedbackState({
    this.feedbacks = const [],
    this.isLoading = false,
    this.error,
  });

  int get pendingCount => feedbacks.where((f) => f.status == 'pending').length;
  int get repliedCount => feedbacks.where((f) => f.status == 'replied').length;

  FeedbackState copyWith({
    List<UserFeedback>? feedbacks,
    bool? isLoading,
    String? error,
  }) {
    return FeedbackState(
      feedbacks: feedbacks ?? this.feedbacks,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class FeedbackNotifier extends StateNotifier<FeedbackState> {
  final FeedbackRepository _repository;

  FeedbackNotifier(this._repository) : super(const FeedbackState(isLoading: true)) {
    loadFeedbacks();
  }

  Future<void> loadFeedbacks() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final list = await _repository.fetchAllFeedbacks();
      state = state.copyWith(feedbacks: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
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
    state = state.copyWith(isLoading: true, error: null);
    try {
      final item = await _repository.submitFeedback(
        studentId: studentId,
        displayName: displayName,
        category: category,
        message: message,
        userContactEmail: userContactEmail,
        adminReplyEmail: adminReplyEmail,
        userId: userId,
      );
      final updatedList = [item, ...state.feedbacks.where((f) => f.id != item.id)];
      state = state.copyWith(feedbacks: updatedList, isLoading: false);
      return item;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> adminReplyFeedback({
    required String feedbackId,
    required String replyMessage,
    required String adminReplyEmail,
  }) async {
    try {
      await _repository.adminReplyFeedback(
        feedbackId: feedbackId,
        replyMessage: replyMessage,
        adminReplyEmail: adminReplyEmail,
      );
      await loadFeedbacks();
    } catch (e) {
      state = state.copyWith(error: e.toString());
      rethrow;
    }
  }
}

final feedbackProvider =
    StateNotifierProvider<FeedbackNotifier, FeedbackState>((ref) {
  final repo = ref.watch(feedbackRepositoryProvider);
  return FeedbackNotifier(repo);
});

