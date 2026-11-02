import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../data/models/reward.dart';
import '../../../../logic/providers/reward_provider.dart';

class AdminVoucherDialog extends ConsumerStatefulWidget {
  final RewardMilestone? reward; // null if creating new

  const AdminVoucherDialog({super.key, this.reward});

  @override
  ConsumerState<AdminVoucherDialog> createState() => _AdminVoucherDialogState();
}

class _AdminVoucherDialogState extends ConsumerState<AdminVoucherDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _catchesController;
  late final TextEditingController _codeController;
  late String _category;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.reward;
    _titleController = TextEditingController(text: r?.title ?? '');
    _descController = TextEditingController(text: r?.description ?? '');
    _catchesController = TextEditingController(text: (r?.requiredCatches ?? 5).toString());
    _codeController = TextEditingController(text: r?.voucherCode ?? 'DTU-${DateTime.now().millisecondsSinceEpoch % 10000}');
    _category = r?.category ?? 'voucher';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _catchesController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final title = _titleController.text.trim();
    final desc = _descController.text.trim();
    final requiredCatches = int.tryParse(_catchesController.text.trim()) ?? 5;
    final code = _codeController.text.trim().toUpperCase();

    final isNew = widget.reward == null;
    final id = widget.reward?.id ?? 'rwd-${DateTime.now().millisecondsSinceEpoch}';

    final updated = RewardMilestone(
      id: id,
      title: title,
      description: desc,
      requiredCatches: requiredCatches,
      voucherCode: code,
      category: _category,
      isClaimed: widget.reward?.isClaimed ?? false,
      claimedBy: widget.reward?.claimedBy,
      claimedAt: widget.reward?.claimedAt,
    );

    bool success;
    if (isNew) {
      success = await ref.read(rewardProvider.notifier).addReward(updated);
    } else {
      success = await ref.read(rewardProvider.notifier).editReward(updated);
    }

    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.pop(context, success);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? (isNew ? 'Đã tạo voucher "$title" thành công!' : 'Đã cập nhật voucher!')
              : 'Thao tác thất bại. Vui lòng thử lại.'),
          backgroundColor: success ? GameColors.primary : GameColors.warningRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.reward == null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: GameColors.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.confirmation_number_rounded, color: GameColors.primary, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isNew ? 'Thêm Voucher / Phần Thưởng' : 'Sửa Voucher',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Tiêu đề
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tên phần thưởng / Voucher *',
                    hintText: 'Ví dụ: Trà Sữa Căn Tin Miễn Phí',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Vui lòng nhập tên quà' : null,
                ),
                const SizedBox(height: 12),

                // Mô tả
                TextFormField(
                  controller: _descController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả chi tiết',
                    hintText: 'Điều kiện áp dụng tại trường...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                // Số Cò cần để mở khóa & Thể loại
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _catchesController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Số Cò cần bắt *',
                          hintText: 'Ví dụ: 5',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final num = int.tryParse(v ?? '');
                          if (num == null || num <= 0) return 'Nhập số > 0';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _category,
                        decoration: const InputDecoration(
                          labelText: 'Thể loại',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'voucher', child: Text('Voucher')),
                          DropdownMenuItem(value: 'item', child: Text('Vật phẩm')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _category = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Mã code
                TextFormField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: 'Mã Voucher (Code) *',
                    hintText: 'Ví dụ: DTU-TRA-SUA-01',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Nhập mã code' : null,
                ),
                const SizedBox(height: 20),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _isSaving ? null : () => Navigator.pop(context),
                      child: const Text('Hủy', style: TextStyle(color: GameColors.textMuted)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GameColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(isNew ? 'Thêm mới' : 'Lưu thay đổi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

