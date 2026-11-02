import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/reward_provider.dart';
import '../../widgets/ui_kit.dart';
import '../collection/collection_screen.dart';
import '../history/catch_history_screen.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../mission/mission_screen.dart';
import '../settings/settings_screen.dart';
import '../support/support_screen.dart';

/// Màn hình Cá nhân (mockup #12).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const int catchesPerLevel = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final profile = authState.profile;
    final rewards = ref.watch(rewardProvider).rewards;
    final claimed = rewards.where((r) => r.isClaimed).length;

    final catches = profile.totalCatches;
    final level = catches ~/ catchesPerLevel + 1;
    final levelProgress = (catches % catchesPerLevel) / catchesPerLevel;
    // TODO: thay bằng điểm thật khi bảng profiles có cột points.
    final points = catches * 10;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFE6E8),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: GameColors.softShadow(0.1),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      profile.avatarUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const AppMascot(
                        fit: BoxFit.cover,
                        alignment: Alignment(0, -0.85),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '#${profile.studentId}',
                        style: const TextStyle(
                          color: GameColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                      if (profile.isAdmin)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.amber.shade700, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield_rounded, size: 12, color: Colors.amber.shade800),
                              const SizedBox(width: 4),
                              Text(
                                'QUẢN TRỊ VIÊN (ADMIN)',
                                style: TextStyle(
                                  color: Colors.amber.shade900,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (authState.isAuthorizedAdmin)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade400, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.remove_red_eye_rounded, size: 12, color: Colors.blue.shade700),
                              const SizedBox(width: 4),
                              Text(
                                'GÓC NHÌN SINH VIÊN (ADMIN)',
                                style: TextStyle(
                                  color: Colors.blue.shade800,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Level
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Lv.$level',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${catches % catchesPerLevel} / $catchesPerLevel Cò',
                        style: const TextStyle(
                          color: GameColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: levelProgress,
                      minHeight: 10,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Stats
            Row(
              children: [
                _Stat(label: 'Cò đã bắt', value: '$catches'),
                const SizedBox(width: 12),
                _Stat(label: 'Điểm tích lũy', value: '$points'),
                const SizedBox(width: 12),
                _Stat(label: 'Voucher', value: '$claimed'),
              ],
            ),
            const SizedBox(height: 20),

            // Menu
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  _MenuTile(
                    icon: Icons.checkroom_rounded,
                    label: 'Bộ sưu tập Cò',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CollectionScreen()),
                    ),
                  ),
                  _MenuTile(
                    icon: Icons.emoji_events_outlined,
                    label: 'Nhiệm vụ & Thành tích',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MissionScreen()),
                    ),
                  ),
                  _MenuTile(
                    icon: Icons.leaderboard_rounded,
                    label: 'Bảng Xếp Hạng DTU',
                    subtitle: 'Xem vị trí của bạn trong bảng vàng toàn trường',
                    iconColor: const Color(0xFFE11D48),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LeaderboardScreen()),
                    ),
                  ),
                  _MenuTile(
                    icon: Icons.history_rounded,
                    label: 'Lịch sử bắt Cò',
                    subtitle: 'Nhật ký các chú Cò bạn đã thu phục',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CatchHistoryScreen()),
                    ),
                  ),
                  if (authState.isAuthorizedAdmin || profile.isAdmin)
                    _MenuTile(
                      icon: profile.isAdmin
                          ? Icons.remove_red_eye_outlined
                          : Icons.admin_panel_settings_rounded,
                      label: profile.isAdmin
                          ? 'Xem thử giao diện Sinh Viên'
                          : 'Quay lại chế độ Quản Trị Viên (Admin)',
                      subtitle: profile.isAdmin
                          ? 'Tạm ẩn công cụ để trải nghiệm như sinh viên'
                          : 'Khôi phục toàn bộ đặc quyền & công cụ Admin',
                      iconColor: profile.isAdmin ? Colors.blue.shade700 : Colors.amber.shade800,
                      onTap: () {
                        ref.read(authProvider.notifier).toggleAdminRole();
                        final isNowAdmin = !profile.isAdmin;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isNowAdmin
                                ? 'Đã quay lại chế độ Quản Trị Viên (Admin)!'
                                : 'Đã tạm chuyển sang góc nhìn Sinh Viên.'),
                            backgroundColor: isNowAdmin
                                ? GameColors.primary
                                : GameColors.textMuted,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  _MenuTile(
                    icon: Icons.settings_outlined,
                    label: 'Cài đặt',
                    subtitle: 'Đổi tên hiển thị, đổi avatar, đổi ngôn ngữ',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SettingsScreen()),
                    ),
                  ),
                  _MenuTile(
                    icon: Icons.help_outline_rounded,
                    label: 'Hỗ trợ & Trợ giúp',
                    subtitle: 'Hotline DTU, FAQ & Gửi phản hồi',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SupportScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SecondaryButton(
              label: 'Đăng xuất',
              icon: Icons.logout_rounded,
              onPressed: () => showSignOutDialog(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: GameColors.textMuted),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? iconColor;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = iconColor ?? GameColors.primary;
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: effectiveColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: effectiveColor, size: 20),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          color: iconColor != null && iconColor != GameColors.primary ? effectiveColor : null,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: const TextStyle(fontSize: 11.5, color: GameColors.textMuted),
            )
          : null,
      trailing: const Icon(Icons.chevron_right_rounded, color: GameColors.textHint),
    );
  }
}
