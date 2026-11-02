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
  int _customSpawnCount = 10;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _selectedCampusId = widget.activeCampusId;
    _currentLimit = ref.read(spawnProvider.notifier).maxSpawnsLimit.toDouble().clamp(10, 800);
  }

  Future<void> _updateLimit(double value) async {
    setState(() {
      _currentLimit = value;
      _isProcessing = true;
    });
    await ref.read(spawnProvider.notifier).updateMaxSpawns(value.round());
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _spawnCoo({required bool clearExisting}) async {
    setState(() => _isProcessing = true);
    await ref.read(spawnProvider.notifier).adminRespawnCampus(
          _selectedCampusId,
          _customSpawnCount,
          clearExisting: clearExisting,
        );
    if (mounted) {
      setState(() => _isProcessing = false);
      final msg = clearExisting
          ? 'Đã làm mới và rải $_customSpawnCount con Cò ngẫu nhiên trong khuôn viên!'
          : 'Đã sinh thêm $_customSpawnCount con Cò vào khuôn viên trường!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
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
          content: Text('Đã khôi phục danh sách 200 Cò chuẩn theo cân bằng game.'),
          backgroundColor: GameColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final spawns = ref.watch(spawnProvider).spawns;
    final campusSpawns = spawns
        .where((s) => _selectedCampusId == 'quang_trung' ? s.lat > 16.07 : s.lat < 16.07)
        .toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
              const SizedBox(height: 14),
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
                          'Điều chỉnh số lượng và tạo Cò theo ý muốn',
                          style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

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
              const SizedBox(height: 14),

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
                        const Text('Cơ sở hiện tại', style: TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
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
                        const Text('Toàn bộ bản đồ', style: TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          '${spawns.length} con',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: GameColors.accent),
                        ),
                      ],
                    ),
                    Container(height: 24, width: 1, color: GameColors.border),
                    Column(
                      children: [
                        const Text('Giới hạn tối đa', style: TextStyle(fontSize: 11.5, color: GameColors.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          '${_currentLimit.round()} / 800',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.deepPurple),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // KHUYẾN NGHỊ PHÂN BỔ CÒ CHO KHUÔN VIÊN RỘNG (120 HOÀNG MINH THẢO 3.5HA)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.blue.shade50,
                      Colors.indigo.shade50,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lightbulb_rounded, color: Colors.indigo.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Khuyến nghị phân bổ cho sự kiện 200 - 300 người',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.indigo.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _selectedCampusId == '120_hoang_minh_thao'
                          ? '• Cơ sở 120 Hoàng Minh Thảo rộng ~3.5 ha (35,000m²). Nếu 200-300 sinh viên cùng chơi, mức 200 Cò sẽ bị bắt hết sau 3-5 phút.\n• Đề xuất: Đặt 350 - 500 Cò + Hồi sinh tự động sau 25s để luôn có quà cho mọi sinh viên.'
                          : '• Cơ sở 03 & K7/25 Quang Trung diện tích ~0.5 ha (5,000m²), khuôn viên tập trung.\n• Đề xuất: Đặt 100 - 150 Cò để đảm bảo mật độ vừa phải, không quá dày đặc.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.indigo.shade800,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.flash_on_rounded, size: 16, color: Colors.white),
                          backgroundColor: Colors.indigo.shade600,
                          label: const Text(
                            'Áp dụng 350 Cò (120 HMT)',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                          onPressed: _isProcessing ? null : () async {
                            setState(() {
                              _selectedCampusId = '120_hoang_minh_thao';
                              _customSpawnCount = 350;
                            });
                            await _updateLimit(500);
                            await _spawnCoo(clearExisting: true);
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.flash_on_rounded, size: 16, color: Colors.white),
                          backgroundColor: Colors.blue.shade600,
                          label: const Text(
                            'Áp dụng 120 Cò (Quang Trung)',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                          onPressed: _isProcessing ? null : () async {
                            setState(() {
                              _selectedCampusId = 'quang_trung';
                              _customSpawnCount = 120;
                            });
                            await _updateLimit(200);
                            await _spawnCoo(clearExisting: true);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 1. Slider điều chỉnh giới hạn Cò tối đa (Lên tới 800 con)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Giới hạn Cò tối đa:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  Text(
                    '${_currentLimit.round()} con (Tối đa 800)',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: GameColors.primary, fontSize: 14),
                  ),
                ],
              ),
              Slider(
                value: _currentLimit,
                min: 10,
                max: 800,
                divisions: 79,
                activeColor: GameColors.primary,
                label: '${_currentLimit.round()} con',
                onChanged: _isProcessing ? null : (val) => setState(() => _currentLimit = val),
                onChangeEnd: (val) => _updateLimit(val),
              ),
              const SizedBox(height: 12),

              // 2. KHU VỰC TÙY CHỈNH SỐ LƯỢNG TẠO CÒ
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tùy chỉnh số lượng tạo Cò:',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$_customSpawnCount con',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Quick count chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [10, 30, 50, 100, 200, 350, 500].map((count) {
                        final isSel = _customSpawnCount == count;
                        return ChoiceChip(
                          label: Text('$count con'),
                          selected: isSel,
                          selectedColor: Colors.amber.shade600,
                          labelStyle: TextStyle(
                            color: isSel ? Colors.white : GameColors.text,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                          onSelected: (val) {
                            if (val) setState(() => _customSpawnCount = count);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),

                    // Slider chỉnh số lượng tạo Cò
                    Slider(
                      value: _customSpawnCount.toDouble().clamp(1, 500),
                      min: 1,
                      max: 500,
                      divisions: 100,
                      activeColor: Colors.amber.shade700,
                      label: '$_customSpawnCount con',
                      onChanged: _isProcessing
                          ? null
                          : (val) => setState(() => _customSpawnCount = val.round()),
                    ),
                    const SizedBox(height: 6),

                    // 2 Nút Sinh Cò
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: GameColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                            label: Text('Sinh thêm $_customSpawnCount con', style: const TextStyle(fontSize: 12)),
                            onPressed: _isProcessing ? null : () => _spawnCoo(clearExisting: false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: Text('Làm mới & Tạo $_customSpawnCount con', style: const TextStyle(fontSize: 12)),
                            onPressed: _isProcessing ? null : () => _spawnCoo(clearExisting: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Nút dọn dẹp & khôi phục
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: GameColors.warningRed,
                        side: const BorderSide(color: GameColors.warningRed),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                      label: const Text('Dọn sạch Cò', style: TextStyle(fontSize: 12)),
                      onPressed: _isProcessing ? null : _clearAll,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: GameColors.primary,
                        side: const BorderSide(color: GameColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.restore_rounded, size: 17),
                      label: const Text('Khôi phục 200 Cò', style: TextStyle(fontSize: 12)),
                      onPressed: _isProcessing ? null : _resetDefault,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
