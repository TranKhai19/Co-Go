import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../data/models/user_feedback.dart';
import '../../../../logic/providers/feedback_provider.dart';

class AdminFeedbackManagementSheet extends ConsumerStatefulWidget {
  const AdminFeedbackManagementSheet({super.key});

  @override
  ConsumerState<AdminFeedbackManagementSheet> createState() =>
      _AdminFeedbackManagementSheetState();
}

class _AdminFeedbackManagementSheetState
    extends ConsumerState<AdminFeedbackManagementSheet> {
  String _selectedFilter = 'all'; // 'all', 'pending', 'replied'

  void _showReplyDialog(BuildContext context, UserFeedback feedback) {
    final replyController = TextEditingController(text: feedback.adminReply ?? '');
    final adminEmailController = TextEditingController(text: feedback.adminReplyEmail);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.indigo.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.reply_rounded, color: Colors.indigo, size: 20),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Trả Lời Yêu Cầu #${feedback.id}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: GameColors.surfaceLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: GameColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sinh viên: ${feedback.displayName} (${feedback.studentId})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Email gửi tới: ${feedback.userContactEmail.isNotEmpty ? feedback.userContactEmail : "Chưa cung cấp"}',
                      style: const TextStyle(fontSize: 11.5, color: Colors.blue),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nội dung: "${feedback.message}"',
                      style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: GameColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Email Admin Gửi Trả Lời:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: adminEmailController,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              const Text(
                'Nội dung Admin Phản Hồi:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: replyController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Nhập câu trả lời hoặc hướng dẫn xử lý...',
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final reply = replyController.text.trim();
              if (reply.isEmpty) return;

              Navigator.pop(ctx);
              await ref.read(feedbackProvider.notifier).adminReplyFeedback(
                    feedbackId: feedback.id,
                    replyMessage: reply,
                    adminReplyEmail: adminEmailController.text.trim(),
                  );

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Colors.green,
                    content: Text('Đã cập nhật câu trả lời phản hồi thành công!'),
                  ),
                );
              }
            },
            child: const Text('Gửi Phản Hồi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(feedbackProvider);

    final filteredList = state.feedbacks.where((f) {
      if (_selectedFilter == 'pending') return f.status == 'pending';
      if (_selectedFilter == 'replied') return f.status == 'replied';
      return true;
    }).toList();

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thanh kéo
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.mark_email_unread_rounded, color: Colors.indigo, size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hộp Thư Phản Hồi Sinh Viên (Admin)',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Xem ý kiến, báo lỗi và gửi thư trả lời cho sinh viên',
                          style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Làm mới',
                    onPressed: () => ref.read(feedbackProvider.notifier).loadFeedbacks(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('Tất cả (${state.feedbacks.length})'),
                      selected: _selectedFilter == 'all',
                      onSelected: (val) {
                        if (val) setState(() => _selectedFilter = 'all');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('Chờ xử lý (${state.pendingCount})'),
                      selected: _selectedFilter == 'pending',
                      selectedColor: Colors.amber.shade100,
                      labelStyle: TextStyle(
                        color: _selectedFilter == 'pending' ? Colors.amber.shade900 : null,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedFilter = 'pending');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('Đã trả lời (${state.repliedCount})'),
                      selected: _selectedFilter == 'replied',
                      selectedColor: Colors.green.shade100,
                      labelStyle: TextStyle(
                        color: _selectedFilter == 'replied' ? Colors.green.shade900 : null,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedFilter = 'replied');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Danh sách Feedback
              Expanded(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filteredList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.inbox_rounded, size: 48, color: Colors.grey.shade300),
                                const SizedBox(height: 8),
                                const Text(
                                  'Chưa có phản hồi nào trong mục này',
                                  style: TextStyle(color: GameColors.textMuted, fontSize: 13),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: filteredList.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final f = filteredList[i];
                              final isReplied = f.isReplied;

                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isReplied ? Colors.green.shade200 : Colors.amber.shade300,
                                    width: 1.2,
                                  ),
                                  boxShadow: GameColors.softShadow(0.04),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Row mã ticket & trạng thái
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '#${f.id}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isReplied ? Colors.green.shade50 : Colors.amber.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isReplied ? Colors.green : Colors.amber.shade700,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            isReplied ? 'ĐÃ TRẢ LỜI' : 'CHỜ XỬ LÝ',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              color: isReplied ? Colors.green.shade800 : Colors.amber.shade900,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '${f.createdAt.hour.toString().padLeft(2, '0')}:${f.createdAt.minute.toString().padLeft(2, '0')} • ${f.createdAt.day}/${f.createdAt.month}',
                                          style: const TextStyle(fontSize: 11, color: GameColors.textMuted),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),

                                    // Danh mục & Người gửi
                                    Row(
                                      children: [
                                        const Icon(Icons.person_pin_rounded, size: 16, color: GameColors.primary),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${f.displayName} (${f.studentId})',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Chủ đề: ${f.category}',
                                      style: const TextStyle(fontSize: 11.5, color: Colors.indigo, fontWeight: FontWeight.w600),
                                    ),
                                    if (f.userContactEmail.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(Icons.email_outlined, size: 14, color: GameColors.textMuted),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Email nhận phản hồi: ${f.userContactEmail}',
                                            style: const TextStyle(fontSize: 11.5, color: GameColors.textMuted),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 8),

                                    // Nội dung phản hồi
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: GameColors.surfaceLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        f.message,
                                        style: const TextStyle(fontSize: 12.5, color: GameColors.text, height: 1.3),
                                      ),
                                    ),

                                    // Trường Email Admin Trả Lời & Câu trả lời đã gửi
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isReplied ? Colors.green.shade50 : Colors.indigo.shade50,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isReplied ? Colors.green.shade200 : Colors.indigo.shade200,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.admin_panel_settings_rounded,
                                                size: 15,
                                                color: isReplied ? Colors.green.shade800 : Colors.indigo,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Email Admin phản hồi: ${f.adminReplyEmail}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: isReplied ? Colors.green.shade900 : Colors.indigo.shade900,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (f.adminReply != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              'Câu trả lời: ${f.adminReply}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.green.shade900,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    // Nút Trả Lời / Chỉnh sửa trả lời
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isReplied ? Colors.teal : Colors.indigo,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        icon: Icon(isReplied ? Icons.edit_note_rounded : Icons.reply_rounded, size: 16),
                                        label: Text(
                                          isReplied ? 'Sửa Câu Trả Lời' : 'Trả Lời Sinh Viên',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                        onPressed: () => _showReplyDialog(context, f),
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
      ),
    );
  }
}
