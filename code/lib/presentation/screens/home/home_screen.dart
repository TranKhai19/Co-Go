import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/models/co_type.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/leaderboard_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/nav_provider.dart';
import '../../../logic/providers/spawn_provider.dart';
import '../../widgets/ui_kit.dart';
import '../collection/collection_screen.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../mission/mission_screen.dart';

/// Màn hình Home (mockup #3): lời chào, banner sự kiện, lối tắt,
/// Cò hiếm đang xuất hiện và nhiệm vụ hôm nay.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _rarityRank = {'boss': 3, 'very_rare': 2, 'rare': 1, 'common': 0};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authProvider).profile;
    final spawnState = ref.watch(spawnProvider);

    final spawns = [...spawnState.spawns]..sort((a, b) =>
        (_rarityRank[b.coType?.rarity] ?? 0)
            .compareTo(_rarityRank[a.coType?.rarity] ?? 0));

    void goTab(int i) => ref.read(navIndexProvider.notifier).state = i;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(spawnProvider.notifier).loadSpawns(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              _Header(
                name: profile.fullName,
                catches: profile.totalCatches,
                avatarUrl: profile.avatarUrl,
              ),
              if (!profile.isAdmin && !ref.watch(locationProvider).hasRealGpsFix) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {
                    ref.read(locationProvider.notifier).requestPermissionAndStart();
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFDBA74), width: 1.2),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade100,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.location_searching_rounded, color: Colors.orange.shade800, size: 18),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chưa kích hoạt định vị GPS',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF9A3412)),
                              ),
                              Text(
                                'Chạm để cấp quyền và quét Cò quanh trường',
                                style: TextStyle(fontSize: 11, color: Color(0xFFC2410C)),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            ref.read(locationProvider.notifier).requestPermissionAndStart();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GameColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Bật ngay', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _EventBanner(onJoin: () => goTab(NavTab.map)),
              const SizedBox(height: 20),
              _QuickActions(
                onMap: () => goTab(NavTab.map),
                onCollection: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CollectionScreen()),
                ),
                onVoucher: () => goTab(NavTab.rewards),
                onLeaderboard: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
                ),
                onMission: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MissionScreen()),
                ),
              ),
              const SizedBox(height: 14),
              _LeaderboardBannerCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
                ),
              ),
              const SizedBox(height: 24),
              SectionHeader(
                title: 'Cò hiếm đang xuất hiện',
                actionLabel: 'Xem tất cả',
                onAction: () => goTab(NavTab.map),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 128,
                child: spawnState.isLoading && spawns.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : spawns.isEmpty
                        ? const _EmptySpawns()
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: spawns.length.clamp(0, 10),
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (_, i) => _SpawnCard(
                              spawn: spawns[i],
                              onTap: () => goTab(NavTab.map),
                            ),
                          ),
              ),
              const SizedBox(height: 24),
              _DailyMission(progress: profile.totalCatches.clamp(0, 3)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String name;
  final int catches;
  final String avatarUrl;

  const _Header({
    required this.name,
    required this.catches,
    this.avatarUrl = 'assets/images/mascot/co_mascot.png',
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFE6E8),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: GameColors.softShadow(0.08),
          ),
          child: ClipOval(
            child: Image.asset(
              avatarUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const AppMascot(
                fit: BoxFit.cover,
                alignment: Alignment(0, -0.85),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Xin chào,',
                style: TextStyle(fontSize: 13, color: GameColors.textMuted),
              ),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: GameColors.primary,
                ),
              ),
            ],
          ),
        ),
        CoinBadge(value: catches),
        const SizedBox(width: 8),
        const CircleIconButton(
          icon: Icons.notifications_none_rounded,
          size: 40,
        ),
      ],
    );
  }
}

class _EventBanner extends StatelessWidget {
  final VoidCallback onJoin;

  const _EventBanner({required this.onJoin});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2B6CD9), Color(0xFF5BA4F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B6CD9).withOpacity(0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.35,
              child: Image.asset(
                'assets/images/bg/campus.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.3),
                errorBuilder: (_, __, ___) => const SizedBox(),
              ),
            ),
          ),
          const Positioned(
            right: -6,
            bottom: -18,
            top: 4,
            child: AppMascot(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 120, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sự kiện chào đón',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Text(
                  'Tân sinh viên 2026',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onJoin,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: GameColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tham gia ngay',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        SizedBox(width: 6),
                        CircleAvatar(
                          radius: 9,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.chevron_right_rounded,
                              size: 16, color: GameColors.primary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  final VoidCallback onMap;
  final VoidCallback onCollection;
  final VoidCallback onVoucher;
  final VoidCallback onLeaderboard;
  final VoidCallback onMission;

  const _QuickActions({
    required this.onMap,
    required this.onCollection,
    required this.onVoucher,
    required this.onLeaderboard,
    required this.onMission,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.location_on_outlined, 'Bản đồ', const Color(0xFF3B82F6), onMap),
      (Icons.checkroom_rounded, 'Collection', const Color(0xFF22C55E), onCollection),
      (Icons.confirmation_number_outlined, 'Voucher', const Color(0xFFF59E0B), onVoucher),
      (Icons.emoji_events_outlined, 'Xếp hạng', const Color(0xFFE11D48), onLeaderboard),
      (Icons.card_giftcard_rounded, 'Nhiệm vụ', GameColors.primary, onMission),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: items.map((it) {
        return GestureDetector(
          onTap: it.$4,
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: GameColors.softShadow(),
                ),
                child: Icon(it.$1, color: it.$3, size: 26),
              ),
              const SizedBox(height: 6),
              Text(
                it.$2,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: GameColors.text,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _LeaderboardBannerCard extends ConsumerWidget {
  final VoidCallback onTap;

  const _LeaderboardBannerCard({required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lbState = ref.watch(leaderboardProvider);
    final topEntry = lbState.entries.isNotEmpty ? lbState.entries.first : null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
          boxShadow: GameColors.softShadow(0.06),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.emoji_events_rounded, color: Color(0xFFD97706), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bảng Xếp Hạng DTU',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: GameColors.text,
                    ),
                  ),
                  Text(
                    topEntry != null
                        ? 'Top 1: ${topEntry.fullName} (${topEntry.totalCatches} Cò)'
                        : 'Xem bảng vinh danh thợ săn Cò DTU',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: GameColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: GameColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _SpawnCard extends StatelessWidget {
  final ActiveSpawn spawn;
  final VoidCallback onTap;

  const _SpawnCard({required this.spawn, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rarity = spawn.coType?.rarity;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 92,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: GameColors.getRarityTint(rarity),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Expanded(
              child: Image.asset(
                spawn.coType?.spriteAsset ?? CoType.spriteAssetFor(spawn.coTypeId),
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 6),
            RarityChip(rarity: rarity, fontSize: 10),
          ],
        ),
      ),
    );
  }
}

class _EmptySpawns extends StatelessWidget {
  const _EmptySpawns();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Center(
        child: Text(
          'Chưa có Cò nào xuất hiện quanh trường.\nKéo xuống để làm mới!',
          textAlign: TextAlign.center,
          style: TextStyle(color: GameColors.textMuted, fontSize: 13),
        ),
      ),
    );
  }
}

class _DailyMission extends StatelessWidget {
  final int progress;

  const _DailyMission({required this.progress});

  @override
  Widget build(BuildContext context) {
    const goal = 3;
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MissionScreen()),
        );
      },
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Nhiệm vụ hôm nay',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const Spacer(),
                      Text(
                        'Xem tất cả',
                        style: TextStyle(
                          color: GameColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_forward_ios_rounded,
                          size: 11, color: GameColors.primary),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Bắt 3 con Cò thường',
                    style: TextStyle(color: GameColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress / goal,
                            minHeight: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$progress/$goal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4DC),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.redeem_rounded,
                  color: GameColors.primary, size: 30),
            ),
          ],
        ),
      ),
    );
  }
}
