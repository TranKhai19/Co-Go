import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../data/models/active_spawn.dart';
import '../../../data/models/co_type.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/location_provider.dart';
import '../../../logic/providers/nav_provider.dart';
import '../../../logic/providers/spawn_provider.dart';
import '../../widgets/ui_kit.dart';
import '../catch/catch_launcher.dart';

/// Tab "Mini game": danh sách Cò gần bạn, sắp xếp theo khoảng cách,
/// Cò trong tầm radar (≤25m) có thể bắt ngay.
class MinigameHubScreen extends ConsumerWidget {
  const MinigameHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spawnState = ref.watch(spawnProvider);
    final location = ref.watch(locationProvider);
    final isAdmin = ref.watch(authProvider).profile.isAdmin;

    final currentCampus = location.currentCampus;
    final isCurrentCampusQt = (currentCampus?.id ?? 'quang_trung') == 'quang_trung';
    final canSeeLocalSpawns =
        isAdmin || (location.hasRealGpsFix && !location.isOutOfCampus);

    final filtered = isAdmin
        ? spawnState.spawns.where((s) => s.isActive).toList()
        : (canSeeLocalSpawns
            ? spawnState.spawns
                .where((s) =>
                    s.isActive &&
                    s.isVisible &&
                    (isCurrentCampusQt ? s.lat > 16.07 : s.lat <= 16.07))
                .toList()
            : <ActiveSpawn>[]);

    final spawns = [...filtered]..sort((a, b) =>
        (a.distanceToUser ?? double.infinity)
            .compareTo(b.distanceToUser ?? double.infinity));
    final inRange = spawns.where((s) => s.isCatchable).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Mini game bắt Cò')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(spawnProvider.notifier).loadSpawns(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            _HeroCard(
              inRange: inRange,
              campus: location.currentCampus?.shortName,
              onOpenMap: () =>
                  ref.read(navIndexProvider.notifier).state = NavTab.map,
            ),
            const SizedBox(height: 22),
            const SectionHeader(title: 'Cò gần đây'),
            const SizedBox(height: 12),
            if (spawnState.isLoading && spawns.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (spawns.isEmpty)
              const AppCard(
                child: Text(
                  'Chưa có Cò nào xuất hiện. Kéo xuống để làm mới!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: GameColors.textMuted),
                ),
              )
            else
              ...spawns.map((s) => _SpawnRow(
                    spawn: s,
                    onCatch: () => tryOpenCatch(context, ref, s),
                  )),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final int inRange;
  final String? campus;
  final VoidCallback onOpenMap;

  const _HeroCard({required this.inRange, this.campus, required this.onOpenMap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      decoration: BoxDecoration(
        gradient: GameColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: GameColors.primary.withOpacity(0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(
            right: -10,
            bottom: -24,
            top: 6,
            child: AppMascot(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 130, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campus != null ? 'Khuôn viên $campus' : 'Khuôn viên DTU',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  inRange > 0
                      ? '$inRange Cò có thể bắt (≤2m)!'
                      : 'Đến gần trong 2m để bắt Cò',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onOpenMap,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_rounded,
                            size: 16, color: GameColors.primary),
                        SizedBox(width: 6),
                        Text(
                          'Mở bản đồ',
                          style: TextStyle(
                            color: GameColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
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

class _SpawnRow extends StatelessWidget {
  final ActiveSpawn spawn;
  final VoidCallback onCatch;

  const _SpawnRow({required this.spawn, required this.onCatch});

  @override
  Widget build(BuildContext context) {
    final co = spawn.coType;
    final near = spawn.isWithinRadar;
    final dist = spawn.distanceToUser != null
        ? GeoUtils.formatDistance(spawn.distanceToUser!)
        : '--';

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CoSpriteTile(
            asset: co?.spriteAsset ?? CoType.spriteAssetFor(spawn.coTypeId),
            rarity: co?.rarity,
            size: 64,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  co?.name ?? 'Cò DTU',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    RarityChip(rarity: co?.rarity, filled: false, fontSize: 10.5),
                    const SizedBox(width: 8),
                    const Icon(Icons.near_me_rounded,
                        size: 13, color: GameColors.textMuted),
                    const SizedBox(width: 2),
                    Text(dist,
                        style: const TextStyle(
                            fontSize: 12, color: GameColors.textMuted)),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            height: 38,
            child: ElevatedButton(
              onPressed: onCatch,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    near ? GameColors.primary : GameColors.cardMuted,
                foregroundColor: near ? Colors.white : GameColors.textMuted,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: Text(near ? 'Bắt ngay' : 'Lại gần (≤2.5m)'),
            ),
          ),
        ],
      ),
    );
  }
}
