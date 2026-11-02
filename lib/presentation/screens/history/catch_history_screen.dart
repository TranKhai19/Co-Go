import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/catch_record.dart';
import '../../../logic/providers/catch_history_provider.dart';
import '../../widgets/ui_kit.dart';

class CatchHistoryScreen extends ConsumerWidget {
  const CatchHistoryScreen({super.key});

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final difference = now.difference(dt);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} phút trước';
    } else if (difference.inHours < 24 && dt.day == now.day) {
      final hour = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return 'Hôm nay lúc $hour:$min';
    } else {
      final hour = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      return '$hour:$min - $day/$month/${dt.year}';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyState = ref.watch(catchHistoryProvider);
    final records = historyState.records;
    final filtered = historyState.filteredRecords;
    final currentFilter = historyState.filterRarity ?? 'all';

    final totalCatches = records.length;
    final rareCount = records.where((r) => r.rarity != 'common').length;
    final totalExp = historyState.totalExp;

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Lịch sử bắt Cò'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(catchHistoryProvider.notifier).loadHistory();
            },
          ),
        ],
      ),
      body: historyState.isLoading && records.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref.read(catchHistoryProvider.notifier).loadHistory(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  // Header Stats Card
                  _buildStatsHeader(
                    totalCatches: totalCatches,
                    rareCount: rareCount,
                    totalExp: totalExp,
                  ),

                  const SizedBox(height: 18),

                  // Filter Chips
                  _buildFilterChips(ref, currentFilter),

                  const SizedBox(height: 14),

                  // Records list or Empty State
                  if (filtered.isEmpty)
                    _buildEmptyState(currentFilter)
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = filtered[index];
                        return _buildCatchTile(record);
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildStatsHeader({
    required int totalCatches,
    required int rareCount,
    required int totalExp,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.history_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nhật Ký Săn Cò DTU',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Mọi chú Cò bạn đã thu phục tại khuôn viên',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildMiniStat('Đã bắt', '$totalCatches Cò', Icons.flutter_dash),
              Container(width: 1, height: 32, color: Colors.white24),
              _buildMiniStat('Cò Hiếm', '$rareCount con', Icons.stars_rounded),
              Container(width: 1, height: 32, color: Colors.white24),
              _buildMiniStat('EXP', '+$totalExp', Icons.bolt_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: const Color(0xFFFDE047)),
              const SizedBox(width: 4),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(WidgetRef ref, String currentFilter) {
    final filters = [
      ('all', 'Tất cả'),
      ('common', 'Phổ biến'),
      ('rare', 'Hiếm'),
      ('very_rare', 'Cực hiếm'),
      ('boss', 'Boss'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filters.map((f) {
          final isSelected = currentFilter == f.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f.$2),
              selected: isSelected,
              selectedColor: GameColors.primary,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : GameColors.text,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isSelected ? GameColors.primary : GameColors.border,
                ),
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                ref.read(catchHistoryProvider.notifier).setFilter(f.$1);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCatchTile(CatchRecord record) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: GameColors.softShadow(0.04),
        border: Border.all(color: GameColors.border),
      ),
      child: Row(
        children: [
          // Sprite Cò
          Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: GameColors.getRarityTint(record.rarity),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Image.asset(
              record.spriteAsset,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.flutter_dash,
                color: GameColors.primary,
                size: 28,
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Thông tin Cò
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.coName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: GameColors.text,
                        ),
                      ),
                    ),
                    RarityChip(rarity: record.rarity),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 13, color: GameColors.textMuted),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        record.campusName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: GameColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 12, color: GameColors.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      _formatDateTime(record.caughtAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: GameColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '+${record.exp} EXP',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String currentFilter) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: GameColors.softShadow(),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: GameColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.search_off_rounded, color: GameColors.primary, size: 36),
          ),
          const SizedBox(height: 14),
          const Text(
            'Chưa có lịch sử bắt Cò nào',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: GameColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            currentFilter == 'all'
                ? 'Hãy vào khuôn viên DTU và bắt chú Cò đầu tiên!'
                : 'Không có chú Cò nào phù hợp với bộ lọc được chọn.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: GameColors.textMuted),
          ),
        ],
      ),
    );
  }
}

