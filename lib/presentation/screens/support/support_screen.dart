import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../logic/providers/auth_provider.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _feedbackController = TextEditingController();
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
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  void _handleSubmitFeedback() {
    final text = _feedbackController.text.trim();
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

    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _feedbackController.clear();
      });

      final ticketId = 'DTU-${DateTime.now().millisecondsSinceEpoch % 100000}';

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
            'Cảm ơn bạn đã gửi phản hồi!\nMã yêu cầu: #$ticketId\nBan Quản Trị & Đội ngũ Kỹ thuật DTU sẽ xem xét và hỗ trợ bạn trong thời gian sớm nhất.',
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
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;

    return Scaffold(
      backgroundColor: GameColors.bg,
      appBar: AppBar(
        title: const Text('Hỗ trợ & Trợ giúp'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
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
            title: 'Hotline CS 120 Hoàng Minh Thảo',
            value: '0236.3827111',
            color: const Color(0xFF2563EB),
          ),
          const Divider(height: 16),
          _buildContactRow(
            icon: Icons.phone_in_talk_rounded,
            title: 'Hotline CS 03 Quang Trung',
            value: '0236.3650403',
            color: const Color(0xFF2563EB),
          ),
          const Divider(height: 16),
          _buildContactRow(
            icon: Icons.email_outlined,
            title: 'Email Hỗ Trợ Dự Án Cò Go',
            value: 'cogo@dtu.edu.vn / hotro@dtu.edu.vn',
            color: const Color(0xFFD97706),
          ),
          const Divider(height: 16),
          _buildContactRow(
            icon: Icons.location_city_rounded,
            title: 'Văn Phòng Hỗ Trợ Trực Tiếp',
            value: 'VP Đoàn Thanh Niên - Tầng 1 Khuôn viên DTU',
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
        'Làm thế nào để bắt được Cò?',
        'Bạn cần ở bên trong khuôn viên trường ĐH Duy Tân (03 Quang Trung hoặc 120 Hoàng Minh Thảo), bật định vị GPS và di chuyển lại gần chú Cò trong phạm vi 2.5m để phóng lưới bắt.'
      ),
      (
        'Tại sao xuất hiện thông báo "Chậm tay mất rồi"?',
        'Cò Go là trò chơi đua tốc độ trực tuyến theo thời gian thực (Realtime). Nếu hai hoặc nhiều sinh viên cùng phát hiện 1 chú Cò, người nào ném lưới và gửi lệnh về máy chủ trước vài mili-giây sẽ giành được Cò.'
      ),
      (
        'Cách nhận và sử dụng Voucher / Quà tặng?',
        'Sau khi tích lũy đủ số Cò tương ứng với mốc phần thưởng, hãy vào tab "Kho quà & Voucher" và bấm "Nhận quà". Bạn xuất trình mã QR cho nhân viên Căn-tin hoặc VP Đoàn để nhận quà thực tế.'
      ),
      (
        'Ứng dụng báo "Ngoài khuôn viên trường"?',
        'Vui lòng kiểm tra quyền truy cập vị trí trên thiết bị hoặc trình duyệt. Cò chỉ xuất hiện và cho phép bắt khi bạn đang thực sự có mặt trong khuôn viên trường DTU.'
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        leading: const Icon(Icons.help_outline_rounded, color: GameColors.primary),
        title: const Text(
          'Câu Hỏi Thường Gặp (FAQ)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GameColors.text),
        ),
        children: faqs.map((faq) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
        }).toList(),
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
          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            decoration: InputDecoration(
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
