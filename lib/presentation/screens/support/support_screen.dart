import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../logic/providers/auth_provider.dart';
import '../../../logic/providers/feedback_provider.dart';
import 'widgets/admin_feedback_management_sheet.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _feedbackController = TextEditingController();
  final _emailContactController = TextEditingController();
  String _selectedCategory = 'Lỗi bắt Cò / GPS';
  bool _isSending = false;

  final List<String> _categories = [
    'Lỗi bắt Cò / GPS',
    'Vấn đề đổi Voucher / Quà tặng',
    'Góp ý Cò mới & Tính năng',
    'Báo lỗi tài khoản sinh viên',
    'Vấn đề khác',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profile = ref.read(authProvider).profile;
      if (profile.email.isNotEmpty) {
        _emailContactController.text = profile.email;
      }
    });
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    _emailContactController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmitFeedback() async {
    final text = _feedbackController.text.trim();
    final email = _emailContactController.text.trim();

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.warningRed,
          content: Text('Vui lòng nhập nội dung góp ý hoặc mô tả sự cố!'),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSending = true);
    HapticFeedback.mediumImpact();

    try {
      final profile = ref.read(authProvider).profile;
      final fb = await ref.read(feedbackProvider.notifier).submitFeedback(
            studentId: profile.studentId,
            displayName: profile.displayName,
            category: _selectedCategory,
            message: text,
            userContactEmail: email.isNotEmpty ? email : profile.email,
            adminReplyEmail: 'storkhunting@gmail.com',
            userId: profile.id,
          );

      if (!mounted) return;
      setState(() {
        _isSending = false;
        _feedbackController.clear();
      });

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
              SizedBox(width: 8),
              Text('Gửi thành công!'),
            ],
          ),
          content: Text(
            'Cảm ơn bạn đã gửi phản hồi!\n'
            'Mã yêu cầu: #${fb.id}\n\n'
            'Email nhận phản hồi: ${fb.userContactEmail.isNotEmpty ? fb.userContactEmail : "Chưa cung cấp"}\n'
            'Email Admin trả lời: ${fb.adminReplyEmail}\n\n'
            'Ban Quản Trị & Đội ngũ Kỹ thuật DTU sẽ xem xét và phản hồi trực tiếp tới bạn qua email trong thời gian sớm nhất.',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: GameColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đồng ý', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi gửi phản hồi: $e')),
      );
    }
  }

  void _openAdminFeedbackInbox() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const SizedBox(
        height: 620,
        child: AdminFeedbackManagementSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    final feedbackState = ref.watch(feedbackProvider);

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Hỗ trợ & Trợ giúp'),
        centerTitle: true,
        actions: [
          if (profile.isAdmin)
            IconButton(
              icon: Badge(
                isLabelVisible: feedbackState.pendingCount > 0,
                label: Text('${feedbackState.pendingCount}'),
                child: const Icon(Icons.inbox_rounded),
              ),
              tooltip: 'Hộp thư phản hồi Admin',
              onPressed: _openAdminFeedbackInbox,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Banner Dành Cho Admin (Nếu người dùng có quyền Admin)
          if (profile.isAdmin) ...[
            _buildAdminInboxBanner(feedbackState),
            const SizedBox(height: 18),
          ],

          // Banner Hỗ Trợ DTU
          _buildHeaderBanner(),

          const SizedBox(height: 18),

          // Kênh Liên Hệ Nhanh
          _buildContactChannels(),

          const SizedBox(height: 18),

          // Câu Hỏi Thường Gặp (FAQs)
          _buildFaqSection(),

          const SizedBox(height: 18),

          // Form Gửi Phản Hồi / Báo Lỗi
          _buildFeedbackForm(profile.studentId),
        ],
      ),
    );
  }

  Widget _buildAdminInboxBanner(FeedbackState feedbackState) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.indigo.shade900, Colors.indigo.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.amber, size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HỘP THƯ PHẢN HỒI (DÀNH CHO ADMIN)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      'Xem các ý kiến & báo lỗi sinh viên gửi về',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (feedbackState.pendingCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${feedbackState.pendingCount} Chờ xử lý',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.indigo.shade900,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.mark_email_unread_rounded, size: 18),
              label: Text(
                'Mở Hộp Thư Phản Hồi (${feedbackState.feedbacks.length} thư)',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              onPressed: _openAdminFeedbackInbox,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.3),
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
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Trung Tâm Hỗ Trợ Sinh Viên',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Đoàn Thanh Niên & TT Công Nghệ Thông Tin DTU',
                  style: TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactChannels() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.headset_mic_rounded, color: GameColors.primary, size: 20),
              SizedBox(width: 8),
              Text(
                'Kênh Liên Hệ Chính Thức',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GameColors.text),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildContactRow(
            icon: Icons.phone_in_talk_rounded,
            title: 'Hotline Đại học Duy Tân',
            value: '0236.3827111',
            color: const Color(0xFF2563EB),
          ),
          const Divider(height: 16),
          _buildContactRow(
            icon: Icons.email_outlined,
            title: 'Email Hỗ Trợ Dự Án Cò Go',
            value: 'storkhunting@gmail.com',
            color: const Color(0xFFD97706),
          ),
          const Divider(height: 16),
          _buildContactRow(
            icon: Icons.location_city_rounded,
            title: 'Văn Phòng Hỗ Trợ Trực Tiếp',
            value: 'VP Trường Trí tuệ Nhân tạo & Thông tin, Tầng 10 - 03 Quang Trung',
            color: const Color(0xFF10B981),
          ),
        ],
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
              Text(
                value,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: GameColors.text),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFaqSection() {
    final faqs = [
      (
        'Làm thế nào để bắt được Cò khi ở trong khuôn viên trường?',
        'Bạn cần di chuyển lại gần Cò trong bán kính 5m để Cò xuất hiện trên màn hình, sau đó tiến lại trong cự ly 2.5m để bấm "Bắt Ngay" và quẹt bóng nhắm vào hồng tâm.',
      ),
      (
        'Tại sao tôi đứng ở trường nhưng app báo ở ngoài khuôn viên?',
        'Hãy kiểm tra xem điện thoại của bạn đã bật Định vị chính xác (High Accuracy) chưa, và tránh các góc khuất tầng hầm làm yếu sóng GPS.',
      ),
      (
        'Đổi Voucher nhận quà thật ở đâu?',
        'Vào mục Đổi Thưởng, chọn Voucher bạn đã tích lũy đủ số Cò yêu cầu và mang mã QR đến Văn phòng Đoàn hoặc Căn-tin cơ sở để nhận quà.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.help_outline_rounded, color: GameColors.primary, size: 20),
              SizedBox(width: 8),
              Text(
                'Câu Hỏi Thường Gặp (FAQs)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GameColors.text),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...faqs.map((faq) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GameColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('❓ ', style: TextStyle(fontSize: 13)),
                        Expanded(
                          child: Text(
                            faq.$1,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: GameColors.text),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      faq.$2,
                      style: const TextStyle(fontSize: 12, color: GameColors.textMuted, height: 1.35),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFeedbackForm(String studentId) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.feedback_outlined, color: GameColors.primary, size: 20),
              SizedBox(width: 8),
              Text(
                'Gửi Phản Hồi / Báo Lỗi',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GameColors.text),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Chọn loại phản hồi
          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            decoration: InputDecoration(
              labelText: 'Chủ đề phản hồi',
              filled: true,
              fillColor: GameColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: GameColors.border),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            items: _categories.map((c) {
              return DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)));
            }).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedCategory = val);
            },
          ),
          const SizedBox(height: 12),

          // Email của người dùng nhận phản hồi
          TextField(
            controller: _emailContactController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Email của bạn để nhận phản hồi từ Admin',
              hintText: 'ví dụ: sinhvien@dtu.edu.vn',
              prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18),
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
            ),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),

          // Trường Email Admin trả lời phản hồi
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.indigo.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.indigo.withValues(alpha: 0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.verified_user_rounded, color: Colors.indigo, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Email Admin tiếp nhận & gửi trả lời phản hồi:',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: GameColors.textMuted),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'storkhunting@gmail.com',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.indigo),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Ban Quản Trị DTU sẽ phản hồi chính thức từ địa chỉ email này về hộp thư của bạn.',
                        style: TextStyle(fontSize: 10.5, color: GameColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Nội dung phản hồi
          TextField(
            controller: _feedbackController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Mô tả chi tiết sự cố bạn gặp phải hoặc ý kiến đóng góp...',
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
            ),
          ),
          const SizedBox(height: 14),

          // Nút gửi
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _isSending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: const Text(
              'Gửi Phản Hồi Cho Ban Quản Trị',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            onPressed: _isSending ? null : _handleSubmitFeedback,
          ),
        ],
      ),
    );
  }
}
