import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/locale_provider.dart';
import '../auth/login_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _nameController;
  late String _selectedAvatar;
  bool _isSavingName = false;

  // Danh sách các avatar DTU độc quyền
  static const List<(String, String)> _availableAvatars = [
    ('assets/images/mascot/co_mascot.png', 'Cò Mascot DTU'),
    ('assets/images/logo/co_go_logo_square.png', 'Cò Mũ Cử Nhân'),
    ('assets/images/co/co_tan_sinh_vien.png', 'Cò Tân Sinh Viên'),
    ('assets/images/co/co_diem_danh_ho.png', 'Cò Điểm Danh Hộ'),
    ('assets/images/co/co_chay_diem.png', 'Cò Chạy Điểm'),
    ('assets/images/co/co_thi_ho.png', 'Cò Thi Hộ Boss'),
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    _nameController = TextEditingController(text: profile.fullName);
    _selectedAvatar = profile.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.warningRed,
          content: Text('Tên hiển thị không được để trống!'),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSavingName = true);
    HapticFeedback.mediumImpact();

    await ref.read(authProvider.notifier).updateProfile(fullName: newName);

    if (!mounted) return;
    setState(() => _isSavingName = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF10B981),
        content: Text('Đã đổi tên hiển thị thành "$newName" thành công!'),
      ),
    );
  }

  Future<void> _handleSelectAvatar(String avatarPath) async {
    setState(() {
      _selectedAvatar = avatarPath;
    });
    HapticFeedback.selectionClick();

    await ref.read(authProvider.notifier).updateProfile(avatarUrl: avatarPath);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF10B981),
        content: Text('Đã cập nhật Avatar nhân vật thành công!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final profile = authState.profile;
    final currentLocale = ref.watch(localeProvider);
    final isVi = currentLocale == 'vi';

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: Text(isVi ? 'Cài đặt tài khoản' : 'Settings'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // 1. CHỌN & ĐỔI AVATAR
          _buildCard(
            title: isVi ? 'Avatar Nhân Vật' : 'Character Avatar',
            icon: Icons.face_rounded,
            child: Column(
              children: [
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFFECEE),
                          border: Border.all(color: GameColors.primary, width: 3),
                          boxShadow: GameColors.softShadow(0.12),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            _selectedAvatar,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.flutter_dash,
                              color: GameColors.primary,
                              size: 44,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: GameColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isVi ? 'Chọn hình đại diện bạn thích:' : 'Select your avatar:',
                  style: const TextStyle(fontSize: 12.5, color: GameColors.textMuted),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _availableAvatars.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = _availableAvatars[index];
                      final isSelected = _selectedAvatar == item.$1;

                      return GestureDetector(
                        onTap: () => _handleSelectAvatar(item.$1),
                        child: Column(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected ? const Color(0xFFFFECEE) : Colors.white,
                                border: Border.all(
                                  color: isSelected ? GameColors.primary : GameColors.border,
                                  width: isSelected ? 2.5 : 1.0,
                                ),
                                boxShadow: GameColors.softShadow(isSelected ? 0.08 : 0.02),
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  item.$1,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.flutter_dash),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 64,
                              child: Text(
                                item.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                  color: isSelected ? GameColors.primary : GameColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. ĐỔI TÊN HIỂN THỊ
          _buildCard(
            title: isVi ? 'Tên Hiển Thị' : 'Display Name',
            icon: Icons.badge_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    hintText: isVi ? 'Nhập họ và tên sinh viên' : 'Enter your name',
                    prefixIcon: const Icon(Icons.person_outline_rounded, color: GameColors.primary),
                    suffixIcon: _nameController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _nameController.clear()),
                          )
                        : null,
                    filled: true,
                    fillColor: GameColors.surfaceLight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: GameColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: GameColors.primary, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: _isSavingName
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(
                    isVi ? 'Lưu Tên Hiển Thị' : 'Save Name',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  onPressed: _isSavingName ? null : _handleSaveName,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. ĐỔI NGÔN NGỮ
          _buildCard(
            title: isVi ? 'Ngôn Ngữ Ứng Dụng' : 'App Language',
            icon: Icons.language_rounded,
            child: Column(
              children: [
                _buildLanguageOption(
                  code: 'vi',
                  title: 'Tiếng Việt',
                  subtitle: 'Ngôn ngữ mặc định tại ĐH Duy Tân',
                  flag: '🇻🇳',
                  selected: isVi,
                  onSelect: () {
                    HapticFeedback.selectionClick();
                    ref.read(localeProvider.notifier).setLocale('vi');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text('Đã chuyển ngôn ngữ sang Tiếng Việt 🇻🇳'),
                      ),
                    );
                  },
                ),
                const Divider(height: 16),
                _buildLanguageOption(
                  code: 'en',
                  title: 'English',
                  subtitle: 'International student mode',
                  flag: '🇬🇧',
                  selected: !isVi,
                  onSelect: () {
                    HapticFeedback.selectionClick();
                    ref.read(localeProvider.notifier).setLocale('en');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text('Language switched to English 🇬🇧'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. THÔNG TIN HỆ THỐNG
          _buildCard(
            title: isVi ? 'Thông Tin Hệ Thống' : 'System Info',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                _buildInfoRow('Mã sinh viên', profile.studentId),
                const SizedBox(height: 8),
                _buildInfoRow('Vai trò', profile.isAdmin ? 'Quản Trị Viên (Admin)' : 'Sinh viên DTU'),
                const SizedBox(height: 8),
                _buildInfoRow('Phiên bản', 'Cò Go DTU v2.2.0'),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Nút Đăng Xuất
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: GameColors.warningRed,
              side: const BorderSide(color: GameColors.warningRed),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: Text(
              isVi ? 'Đăng xuất tài khoản' : 'Sign Out',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(isVi ? 'Đăng xuất?' : 'Sign out?'),
                  content: Text(isVi
                      ? 'Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng Cò Go?'
                      : 'Are you sure you want to sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(isVi ? 'Hủy' : 'Cancel'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: GameColors.warningRed),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await ref.read(authProvider.notifier).signOut();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (route) => false,
                        );
                      },
                      child: Text(isVi ? 'Đăng xuất' : 'Sign Out', style: const TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: GameColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: GameColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildLanguageOption({
    required String code,
    required String title,
    required String subtitle,
    required String flag,
    required bool selected,
    required VoidCallback onSelect,
  }) {
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? GameColors.primary : GameColors.text,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: GameColors.textMuted),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: GameColors.primary, size: 22)
            else
              const Icon(Icons.circle_outlined, color: GameColors.border, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, color: GameColors.textMuted)),
        Text(
          value,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: GameColors.text),
        ),
      ],
    );
  }
}
