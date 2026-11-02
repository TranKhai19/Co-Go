import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/leaderboard_entry.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/leaderboard_provider.dart';
import '../../../logic/providers/nav_provider.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leaderboardProvider);
    final authProfile = ref.watch(authProvider).profile;
    final entries = state.entries;

    // Tìm vị trí của người dùng hiện tại
    LeaderboardEntry? currentUserEntry;
    try {
      currentUserEntry = entries.firstWhere((e) => e.userId == authProfile.id || e.isCurrentUser);
    } catch (_) {
      currentUserEntry = null;
    }

    // Top 3 cho Podium
    final top1 = entries.isNotEmpty ? entries[0] : null;
    final top2 = entries.length > 1 ? entries[1] : null;
    final top3 = entries.length > 2 ? entries[2] : null;

    // Danh sách từ top 4 trở đi
    final restEntries = entries.length > 3 ? entries.sublist(3) : <LeaderboardEntry>[];

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Bảng Xếp Hạng DTU'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(leaderboardProvider.notifier).loadLeaderboard();
            },
          ),
        ],
      ),
      body: state.isLoading && entries.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () => ref.read(leaderboardProvider.notifier).loadLeaderboard(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    children: [
                      // Banner giới thiệu
                      _buildHeaderBanner(entries.length),

                      const SizedBox(height: 18),

                      // Bục vinh danh Top 3 Podium
                      if (top1 != null)
                        _buildTopPodium(context, top1: top1, top2: top2, top3: top3),

                      const SizedBox(height: 24),

                      // Tiêu đề danh sách
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        child: Row(
                          children: [
                            Icon(Icons.format_list_numbered_rounded, color: GameColors.primary, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Bảng Xếp Hạng Toàn Trường',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: GameColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Danh sách từ top 4
                      if (restEntries.isEmpty && entries.length <= 3)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: GameColors.softShadow(),
                          ),
                          child: const Center(
                            child: Text(
                              'Hãy bắt Cò ngay để ghi tên mình vào bảng vàng DTU!',
                              style: TextStyle(color: GameColors.textMuted, fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: restEntries.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final entry = restEntries[index];
                            return _buildLeaderboardTile(entry);
                          },
                        ),
                    ],
                  ),
                ),

                // Ghim thanh thứ hạng của người dùng ở đáy màn hình
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: _buildStickyMyRank(context, ref, currentUserEntry, entries),
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderBanner(int totalParticipants) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFB91C1C), Color(0xFFDC2626)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB91C1C).withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Đua Top Thợ Săn Cò DTU',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Bắt Cò càng nhiều • Đổi quà Voucher thả ga!',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$totalParticipants Hunters',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFFB91C1C),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopPodium(
    BuildContext context, {
    required LeaderboardEntry top1,
    LeaderboardEntry? top2,
    LeaderboardEntry? top3,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1E293B),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: GameColors.softShadow(0.15),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Top 2 (Bạc)
              if (top2 != null)
                Expanded(child: _buildPodiumColumn(top2, rank: 2, height: 95, medalColor: const Color(0xFFCBD5E1)))
              else
                const Expanded(child: SizedBox()),

              // Top 1 (Vàng)
              Expanded(child: _buildPodiumColumn(top1, rank: 1, height: 125, medalColor: const Color(0xFFFBBF24))),

              // Top 3 (Đồng)
              if (top3 != null)
                Expanded(child: _buildPodiumColumn(top3, rank: 3, height: 75, medalColor: const Color(0xFFF59E0B)))
              else
                const Expanded(child: SizedBox()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumColumn(
    LeaderboardEntry entry, {
    required int rank,
    required double height,
    required Color medalColor,
  }) {
    final isTop1 = rank == 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Vương miện cho Top 1
        if (isTop1)
          const Padding(
            padding: EdgeInsets.only(bottom: 2),
            child: Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 28),
          )
        else
          const SizedBox(height: 12),

        // Avatar
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: isTop1 ? 64 : 52,
              height: isTop1 ? 64 : 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: medalColor, width: isTop1 ? 3 : 2),
                boxShadow: [
                  BoxShadow(
                    color: medalColor.withOpacity(0.5),
                    blurRadius: isTop1 ? 12 : 6,
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/mascot/co_mascot.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.flutter_dash, color: Colors.white),
                ),
              ),
            ),
            Positioned(
              bottom: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: medalColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: GameColors.softShadow(0.2),
                ),
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    color: isTop1 ? const Color(0xFF78350F) : Colors.black87,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Tên
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            entry.fullName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontWeight: isTop1 ? FontWeight.w800 : FontWeight.w700,
              fontSize: isTop1 ? 13 : 11.5,
            ),
          ),
        ),

        // Số Cò & Vouchers
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.flutter_dash, color: Colors.white70, size: 12),
            const SizedBox(width: 3),
            Text(
              '${entry.totalCatches} Cò',
              style: TextStyle(
                color: medalColor,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Bục đứng
        Container(
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                medalColor.withOpacity(0.35),
                medalColor.withOpacity(0.12),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border.all(color: medalColor.withValues(alpha: 0.4), width: 1),
          ),
          child: Center(
            child: Text(
              'TOP $rank',
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontWeight: FontWeight.w900,
                fontSize: isTop1 ? 16 : 13,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardTile(LeaderboardEntry entry) {
    final isMe = entry.isCurrentUser;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFFFFF1F2) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMe ? GameColors.primary : GameColors.border,
          width: isMe ? 1.5 : 1.0,
        ),
        boxShadow: GameColors.softShadow(isMe ? 0.08 : 0.04),
      ),
      child: Row(
        children: [
          // Số hạng
          Container(
            width: 32,
            alignment: Alignment.center,
            child: Text(
              '#${entry.rank}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isMe ? GameColors.primary : GameColors.textMuted,
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Avatar
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isMe ? GameColors.primary.withOpacity(0.12) : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/mascot/co_mascot.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.person, color: GameColors.textMuted),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Thông tin người chơi & danh hiệu
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isMe ? FontWeight.w900 : FontWeight.w700,
                          color: isMe ? GameColors.primary : GameColors.text,
                        ),
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: GameColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'BẠN',
                          style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      entry.title,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: GameColors.textMuted,
                      ),
                    ),
                    if (entry.vouchersUnlocked > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        '• ${entry.vouchersUnlocked} quà',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Số Cò bắt được
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.flutter_dash, size: 16, color: GameColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    '${entry.totalCatches}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: GameColors.primary,
                    ),
                  ),
                ],
              ),
              const Text(
                'Cò đã bắt',
                style: TextStyle(fontSize: 10, color: GameColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStickyMyRank(
    BuildContext context,
    WidgetRef ref,
    LeaderboardEntry? myEntry,
    List<LeaderboardEntry> entries,
  ) {
    if (myEntry == null) return const SizedBox();

    final myRank = myEntry.rank;
    String motivationText = 'Bạn đang dẫn đầu trường ĐH Duy Tân! 👑';
    if (myRank > 1 && entries.isNotEmpty) {
      final prevEntry = entries[myRank - 2];
      final diff = prevEntry.totalCatches - myEntry.totalCatches + 1;
      motivationText = 'Bắt thêm $diff Cò để vượt lên Hạng #${myRank - 1}!';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: GameColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '#$myRank',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Thành tích của bạn: ${myEntry.totalCatches} Cò',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(
                  motivationText,
                  style: const TextStyle(
                    color: Color(0xFFFBBF24),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
              ref.read(navIndexProvider.notifier).state = NavTab.map;
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_searching_rounded, size: 14),
                SizedBox(width: 4),
                Text('Săn Cò', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
