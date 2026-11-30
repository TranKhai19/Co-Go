import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/co_type.dart';
import '../../../logic/providers/collection_provider.dart';
import '../../widgets/ui_kit.dart';
import 'co_detail_screen.dart';

/// Màn hình Bộ Sưu Tập Cò (Mockup #9)
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(collectionProvider);
    final notifier = ref.read(collectionProvider.notifier);

    final filters = [
      ('Tất cả', 'all'),
      ('Thường', 'common'),
      ('Hiếm', 'rare'),
      ('Rất hiếm', 'very_rare'),
      ('Sử thi', 'boss'),
    ];

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Bộ sưu tập Cò'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CoinBadge(
              value: state.unlockedCount,
              icon: Icons.checkroom_rounded,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: filters.map((f) {
                final selected = state.selectedFilter == f.$2;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.$1),
                    selected: selected,
                    onSelected: (_) => notifier.setFilter(f.$2),
                    selectedColor: GameColors.primary,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : GameColors.text,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: selected ? GameColors.primary : GameColors.border,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // 3-Column Grid
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.76,
                    ),
                    itemCount: state.filteredTypes.length,
                    itemBuilder: (context, index) {
                      final co = state.filteredTypes[index];
                      final isUnlocked = state.isUnlocked(co.id);

                      return _CollectionItemCard(
                        co: co,
                        isUnlocked: isUnlocked,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CoDetailScreen(
                                coType: co,
                                isUnlocked: isUnlocked,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),

          // Bottom Progress Card
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: GameColors.softShadow(0.08),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFFE6E8),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const ClipOval(
                      child: AppMascot(
                        fit: BoxFit.cover,
                        alignment: Alignment(0, -0.6),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Đã thu thập:',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${state.unlockedCount}/${state.totalCount}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: GameColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: state.totalCount > 0
                                ? (state.unlockedCount / state.totalCount)
                                : 0,
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionItemCard extends StatelessWidget {
  final CoType co;
  final bool isUnlocked;
  final VoidCallback onTap;

  const _CollectionItemCard({
    required this.co,
    required this.isUnlocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isUnlocked
              ? GameColors.getRarityTint(co.rarity)
              : GameColors.cardMuted,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isUnlocked
                ? GameColors.getRarityColor(co.rarity).withValues(alpha: 0.3)
                : GameColors.border,
            width: 1.2,
          ),
          boxShadow: GameColors.softShadow(0.04),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(
              child: isUnlocked
                  ? Image.asset(
                      co.spriteAsset,
                      fit: BoxFit.contain,
                    )
                  : ColorFiltered(
                      colorFilter: const ColorFilter.matrix(<double>[
                        0.2, 0.2, 0.2, 0, 40,
                        0.2, 0.2, 0.2, 0, 40,
                        0.2, 0.2, 0.2, 0, 40,
                        0, 0, 0, 0.45, 0,
                      ]),
                      child: Image.asset(
                        co.spriteAsset,
                        fit: BoxFit.contain,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              isUnlocked ? co.name : '???',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: isUnlocked ? GameColors.text : GameColors.textHint,
              ),
            ),
            const SizedBox(height: 4),
            RarityChip(
              rarity: co.rarity,
              fontSize: 9.5,
              filled: isUnlocked,
            ),
          ],
        ),
      ),
    );
  }
}
