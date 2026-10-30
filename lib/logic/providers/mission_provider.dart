import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/mission.dart';
import 'auth_provider.dart';

class MissionState {
  final List<Mission> missions;
  final bool isLoading;

  const MissionState({
    this.missions = const [],
    this.isLoading = false,
  });

  List<Mission> get dailyMissions =>
      missions.where((m) => m.category == 'daily').toList();

  List<Mission> get achievementMissions =>
      missions.where((m) => m.category == 'achievement').toList();

  int get completedDailyCount =>
      dailyMissions.where((m) => m.isCompleted).length;

  MissionState copyWith({
    List<Mission>? missions,
    bool? isLoading,
  }) {
    return MissionState(
      missions: missions ?? this.missions,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class MissionNotifier extends StateNotifier<MissionState> {
  final Ref _ref;

  MissionNotifier(this._ref) : super(const MissionState()) {
    _initMissions();
  }

  void _initMissions() {
    final catches = _ref.read(authProvider).profile.totalCatches;

    final initialList = [
      Mission(
        id: 'daily_01',
        title: 'Bắt 3 chú Cò thường',
        description: 'Đi dạo quanh trường và bắt 3 chú Cò bất kỳ trong ngày',
        current: catches.clamp(0, 3),
        target: 3,
        rewardCoins: 50,
        rewardExp: 100,
        category: 'daily',
        iconName: 'flutter_dash',
      ),
      const Mission(
        id: 'daily_02',
        title: 'Khám phá cơ sở DTU',
        description: 'Mở bản đồ và di chuyển đến khuôn viên trường Duy Tân',
        current: 1,
        target: 1,
        rewardCoins: 30,
        rewardExp: 50,
        category: 'daily',
        iconName: 'place',
      ),
      Mission(
        id: 'daily_03',
        title: 'Săn Cò Hiếm',
        description: 'Bắt thành công 1 chú Cò cấp độ Hiếm trở lên',
        current: (catches >= 2) ? 1 : 0,
        target: 1,
        rewardCoins: 80,
        rewardExp: 150,
        category: 'daily',
        iconName: 'stars',
      ),
      Mission(
        id: 'achieve_01',
        title: 'Thợ săn tập sự',
        description: 'Đạt mốc bắt tổng cộng 5 chú Cò DTU',
        current: catches.clamp(0, 5),
        target: 5,
        rewardCoins: 100,
        rewardExp: 200,
        category: 'achievement',
        iconName: 'military_tech',
      ),
      Mission(
        id: 'achieve_02',
        title: 'Thợ săn cừ khôi',
        description: 'Đạt mốc bắt tổng cộng 15 chú Cò DTU',
        current: catches.clamp(0, 15),
        target: 15,
        rewardCoins: 200,
        rewardExp: 400,
        category: 'achievement',
        iconName: 'emoji_events',
      ),
      Mission(
        id: 'achieve_03',
        title: 'Nhà sưu tập Cò học',
        description: 'Mở khóa 4 loài Cò khác nhau trong Bộ sưu tập',
        current: catches.clamp(0, 4),
        target: 4,
        rewardCoins: 250,
        rewardExp: 500,
        category: 'achievement',
        iconName: 'auto_stories',
      ),
    ];

    state = MissionState(missions: initialList);
  }

  void claimReward(String missionId) {
    final updated = state.missions.map((m) {
      if (m.id == missionId && m.isCompleted) {
        return m.copyWith(isClaimed: true);
      }
      return m;
    }).toList();

    state = state.copyWith(missions: updated);
  }
}

final missionProvider =
    StateNotifierProvider<MissionNotifier, MissionState>((ref) {
  return MissionNotifier(ref);
});
