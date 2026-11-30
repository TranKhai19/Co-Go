import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../logic/providers/campus_boundary_provider.dart';
import '../../../../logic/providers/spawn_provider.dart';

class AdminBoundaryDrawingBar extends ConsumerWidget {
  const AdminBoundaryDrawingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(boundaryProvider);
    final notifier = ref.read(boundaryProvider.notifier);

    final campusName = state.activeCampusId == 'quang_trung'
        ? '03 & K7/25 Quang Trung'
        : '120 Hoàng Minh Thảo';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: GameColors.softShadow(0.18),
        border: Border.all(color: Colors.amber, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.draw_rounded, color: Colors.amber, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Đang vẽ ranh giới • ',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        Text(
                          campusName,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: GameColors.primary),
                        ),
                      ],
                    ),
                    Text(
                      'Đã chọn ${state.editingPoints.length} điểm viền (chạm bản đồ để thêm đỉnh)',
                      style: const TextStyle(fontSize: 11, color: GameColors.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20, color: GameColors.textMuted),
                tooltip: 'Hủy vẽ',
                onPressed: notifier.cancelDrawing,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Tools row
          Row(
            children: [
              // Đổi cơ sở
              DropdownButton<String>(
                value: state.activeCampusId,
                isDense: true,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: GameColors.text),
                items: const [
                  DropdownMenuItem(value: '120_hoang_minh_thao', child: Text('120 HMT')),
                  DropdownMenuItem(value: 'quang_trung', child: Text('Quang Trung')),
                ],
                onChanged: (val) {
                  if (val != null) notifier.changeActiveCampus(val);
                },
              ),
              const Spacer(),

              // Hoàn tác điểm vừa thêm
              TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                icon: const Icon(Icons.undo_rounded, size: 16),
                label: const Text('Undo', style: TextStyle(fontSize: 11.5)),
                onPressed: state.editingPoints.isNotEmpty ? notifier.undoLastPoint : null,
              ),

              // Đặt lại ranh giới gốc
              TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Gốc', style: TextStyle(fontSize: 11.5)),
                onPressed: notifier.resetToDefault,
              ),

              const SizedBox(width: 4),

              // Nút LƯU RANH GIỚI
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: state.isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_rounded, size: 16),
                label: const Text('Lưu viền', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                onPressed: state.isSaving ? null : () async {
                  final savedCampusId = state.activeCampusId;
                  final savedPoints = List.of(state.editingPoints);
                  final ok = await notifier.saveCurrentBoundary();
                  if (context.mounted && ok) {
                    final prunedCount = await ref
                        .read(spawnProvider.notifier)
                        .pruneSpawnsOutsideBoundary(savedCampusId, savedPoints);
                    final pruneNote = prunedCount > 0
                        ? ' (Đã dọn $prunedCount Cò ngoài biên mới)'
                        : '';
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Đã cập nhật ranh giới $campusName thành công!$pruneNote'),
                          backgroundColor: GameColors.primary,
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

