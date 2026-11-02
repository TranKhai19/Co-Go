import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../logic/providers/spawn_provider.dart';

class AdminSpawnControlSheet extends ConsumerStatefulWidget {
  final String activeCampusId;

  const AdminSpawnControlSheet({super.key, required this.activeCampusId});

  @override
  ConsumerState<AdminSpawnControlSheet> createState() => _AdminSpawnControlSheetState();
}

class _AdminSpawnControlSheetState extends ConsumerState<AdminSpawnControlSheet> {
  late String _selectedCampusId;
  late double _currentLimit;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _selectedCampusId = widget.activeCampusId;
    _currentLimit = ref.read(spawnProvider.notifier).maxSpawnsLimit.toDouble();
  }

  Future<void> _updateLimit(double value) async {
    setState(() {
      _currentLimit = value;
      _isProcessing = true;
    });
    await ref.read(spawnProvider.notifier).updateMaxSpawns(value.round());
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _respawnCampus(int count) async {
    setState(() => _isProcessing = true);
    await ref.read(spawnProvider.notifier).adminRespawnCampus(_selectedCampusId, count);
    if (mounted) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã rải $count con Cò ngẫu nhiên bên trong khuôn viên!'),
          backgroundColor: GameColors.primary,
        ),
      );
    }
  }

  Future<void> _clearAll() async {
    setState(() => _isProcessing = true);
    await ref.read(spawnProvider.notifier).adminClearAllSpawns();
    if (mounted) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã dọn sạch toàn bộ Cò trên bản đồ.'),
          backgroundColor: GameColors.warningRed,
        ),
      );
    }
  }

  Future<void> _resetDefault() async {
    setState(() => _isProcessing = true);
    await ref.read(spawnProvider.notifier).resetAllSpawns();
    if (mounted) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã khôi phục danh sách Cò mặc định theo cân bằng game.'),
          backgroundColor: GameColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final spawns = ref.watch(spawnProvider).spawns;
    final campusSpawns = spawns.where((s) => _selectedCampusId == 'quang_trung' ? s.lat > 16.07 : s.lat < 16.07).toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: GameColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.tune_rounded, color: Colors.amber, size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quản lý Spawn Cò (Admin)',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Điều chỉnh số lượng và tần suất Cò xuất hiện',
                        style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Chọn cơ sở áp dụng
            Row(
              children: AppConfig.campuses.map((campus) {
                final isSelected = campus.id == _selectedCampusId;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(campus.shortName),
                      selected: isSelected,
                      selectedColor: GameColors.primary.withOpacity(0.15),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isSelected ? GameColors.primary : GameColors.textMuted,
                        fontSize: 12.5,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCampusId = campus.id);
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Thống kê số lượng hiện tại
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GameColors.cardMuted,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('Đang hoạt động', style: TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(
                        '${campusSpawns.length} con',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: GameColors.primary),
                      ),
                    ],
                  ),
                  Container(height: 24, width: 1, color: GameColors.border),
                  Column(
                    children: [
                      const Text('Giới hạn tối đa', style: TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(
                        '${_currentLimit.round()} con',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: GameColors.accent),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Slider điều chỉnh giới hạn Cò tối đa
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Giới hạn số lượng Cò tối đa:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                Text(
                  '${_currentLimit.round()} con',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: GameColors.primary, fontSize: 15),
                ),
              ],
            ),
            Slider(
              value: _currentLimit,
              min: 5,
              max: 50,
              divisions: 9,
              activeColor: GameColors.primary,
              label: '${_currentLimit.round()} con',
              onChanged: _isProcessing ? null : (val) => setState(() => _currentLimit = val),
              onChangeEnd: (val) => _updateLimit(val),
            ),
            const SizedBox(height: 12),

            // Quick Actions Button
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GameColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('Rải Cò ngẫu nhiên', style: TextStyle(fontSize: 12.5)),
                    onPressed: _isProcessing ? null : () => _respawnCampus(10),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GameColors.warningRed,
                      side: const BorderSide(color: GameColors.warningRed),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                    label: const Text('Dọn sạch Cò', style: TextStyle(fontSize: 12.5)),
                    onPressed: _isProcessing ? null : _clearAll,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                icon: const Icon(Icons.restore_rounded, size: 16),
                label: const Text('Khôi phục Cò mẫu cân bằng 55/28/14/3%', style: TextStyle(fontSize: 12)),
                onPressed: _isProcessing ? null : _resetDefault,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

