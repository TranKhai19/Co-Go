import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/reward.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/reward_provider.dart';
import '../../widgets/ui_kit.dart';
import 'widgets/qr_claim_dialog.dart';

/// Màn hình "Đổi quà" (mockup #11).
class RewardScreen extends ConsumerStatefulWidget {
  const RewardScreen({super.key});

  @override
  ConsumerState<RewardScreen> createState() => _RewardScreenState();
}

class _RewardScreenState extends ConsumerState<RewardScreen> {
  int _categoryTab = 0; // 0: Voucher, 1: Vật phẩm
  bool _onlyAvailable = false;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final rewardState = ref.watch(rewardProvider);
    final userCatches = authState.profile.totalCatches;

    final targetCategory = _categoryTab == 0 ? 'voucher' : 'item';

    var filtered = rewardState.rewards
        .where((r) => r.category == targetCategory)
        .toList();

    if (_onlyAvailable) {
      filtered = filtered
          .where((r) => r.isUnlocked(userCatches) && !r.isClaimed)
          .toList();
    }

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Kho quà & Voucher'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CoinBadge(value: userCatches, icon: Icons.flutter_dash),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(rewardProvider.notifier).loadRewards(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            // Top Main Tabs: Voucher vs Vật phẩm (Mockup #11)
            _SegmentedTabs(
              labels: const ['Voucher', 'Vật phẩm'],
              index: _categoryTab,
              onChanged: (i) => setState(() => _categoryTab = i),
            ),
            const SizedBox(height: 12),

            // Sub-filter: Tất cả / Có thể đổi
            Row(
              children: [
                _FilterChip(
                  label: 'Tất cả',
                  isSelected: !_onlyAvailable,
                  onTap: () => setState(() => _onlyAvailable = false),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Có thể đổi ngay',
                  isSelected: _onlyAvailable,
                  onTap: () => setState(() => _onlyAvailable = true),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (rewardState.isLoading)
              const Padding(
                padding: EdgeInsets.all(32.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      Icon(
                        _categoryTab == 0
                            ? Icons.confirmation_number_outlined
                            : Icons.card_giftcard_outlined,
                        size: 48,
                        color: GameColors.textHint,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _onlyAvailable
                            ? 'Chưa có phần thưởng nào đủ điều kiện đổi lúc này.\nHãy bắt thêm Cò để mở khóa nhé!'
                            : 'Không tìm thấy quà phù hợp.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: GameColors.textMuted,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filtered.map(
                (reward) => _RewardCard(
                  reward: reward,
                  userCatches: userCatches,
                  onRedeem: () => _openClaim(reward),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openClaim(RewardMilestone reward) {
    showDialog(
      context: context,
      builder: (ctx) => QrClaimDialog(
        reward: reward,
        studentId: ref.read(authProvider).profile.studentId,
        onClaimConfirmed: () {
          ref.read(rewardProvider.notifier).claim(reward.id);
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? GameColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? GameColors.primary : GameColors.border,
          ),
          boxShadow: isSelected ? GameColors.softShadow(0.12) : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : GameColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  const _SegmentedTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: GameColors.softShadow(0.05),
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final selected = i == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? GameColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: TextStyle(
                    color: selected ? Colors.white : GameColors.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  final RewardMilestone reward;
  final int userCatches;
  final VoidCallback onRedeem;

  const _RewardCard({
    required this.reward,
    required this.userCatches,
    required this.onRedeem,
  });

  IconData get _icon {
    final t = reward.title.toLowerCase();
    if (t.contains('trà') || t.contains('sữa')) return Icons.local_cafe_rounded;
    if (t.contains('cà phê') || t.contains('coffee')) return Icons.coffee_rounded;
    if (t.contains('in') || t.contains('tài liệu')) return Icons.print_rounded;
    if (t.contains('cơm') || t.contains('ăn')) return Icons.restaurant_rounded;
    if (t.contains('xe') || t.contains('parking')) return Icons.two_wheeler_rounded;
    if (t.contains('móc') || t.contains('khóa')) return Icons.key_rounded;
    if (t.contains('sticker')) return Icons.auto_awesome_rounded;
    if (t.contains('bình') || t.contains('inox')) return Icons.local_drink_rounded;
    if (t.contains('áo') || t.contains('thun')) return Icons.checkroom_rounded;
    return Icons.confirmation_number_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isUnlocked = reward.isUnlocked(userCatches);
    final progress = (userCatches / reward.requiredCatches).clamp(0.0, 1.0);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: isUnlocked
                  ? const Color(0xFFFFF1E6)
                  : GameColors.cardMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isUnlocked ? _icon : Icons.lock_rounded,
              size: 32,
              color: isUnlocked ? GameColors.primary : GameColors.textHint,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reward.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                if (reward.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    reward.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: GameColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.flutter_dash,
                        size: 15, color: GameColors.accent),
                    const SizedBox(width: 4),
                    Text(
                      '${reward.requiredCatches} Cò',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: GameColors.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (!isUnlocked) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$userCatches/${reward.requiredCatches}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: GameColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reward.isClaimed)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: GameColors.success.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: GameColors.success, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Đã đổi',
                        style: TextStyle(
                          color: GameColors.success,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 34,
                  child: ElevatedButton(
                    onPressed: isUnlocked ? onRedeem : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      disabledBackgroundColor: GameColors.cardMuted,
                      disabledForegroundColor: GameColors.textHint,
                    ),
                    child: Text(
                      isUnlocked
                          ? 'Đổi ngay'
                          : 'Còn ${reward.requiredCatches - userCatches}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
