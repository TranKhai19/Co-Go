import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/game_colors.dart';
import '../../../../logic/providers/broadcast_provider.dart';
import '../../../../logic/providers/happy_hour_provider.dart';
import '../../../../logic/providers/online_presence_provider.dart';
import '../../../../logic/providers/spawn_provider.dart';
import '../../support/widgets/admin_feedback_management_sheet.dart';

class AdminLiveOpsSheet extends ConsumerStatefulWidget {
  final String activeCampusId;
  final bool isGodMode;
  final bool isHeatmapVisible;
  final ValueChanged<bool> onToggleGodMode;
  final ValueChanged<bool> onToggleHeatmap;

  const AdminLiveOpsSheet({
    super.key,
    required this.activeCampusId,
    required this.isGodMode,
    required this.isHeatmapVisible,
    required this.onToggleGodMode,
    required this.onToggleHeatmap,
  });

  @override
  ConsumerState<AdminLiveOpsSheet> createState() => _AdminLiveOpsSheetState();
}

class _AdminLiveOpsSheetState extends ConsumerState<AdminLiveOpsSheet> {
  Map<String, dynamic>? _catchStats;
  bool _isLoadingStats = true;
  late bool _isGodMode;
  late bool _isHeatmapVisible;

  @override
  void initState() {
    super.initState();
    _isGodMode = widget.isGodMode;
    _isHeatmapVisible = widget.isHeatmapVisible;
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() => _isLoadingStats = true);
    final stats = await ref.read(spawnProvider.notifier).getLiveCatchAnalytics();
    if (mounted) {
      setState(() {
        _catchStats = stats;
        _isLoadingStats = false;
      });
    }
  }

  void _showDropBossDialog(BuildContext context) {
    int bossCount = 1;
    final titleCtrl = TextEditingController(text: 'Cò Trùm Sử Thi (Event Buổi Tối)');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.military_tech_rounded, color: Colors.amber, size: 24),
              SizedBox(width: 8),
              Text('Thả Cò Boss Đặc Biệt', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kích hoạt sự kiện thả 1-2 Cò Boss Sử Thi (Vàng Kim) cho sinh viên săn tối nay:',
                style: TextStyle(fontSize: 12.5, color: GameColors.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Tên sự kiện / Tiêu đề Cò Boss',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text('Số lượng Cò Boss:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  ChoiceChip(
                    label: const Text('1 con'),
                    selected: bossCount == 1,
                    onSelected: (val) {
                      if (val) setDlgState(() => bossCount = 1);
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('2 con'),
                    selected: bossCount == 2,
                    onSelected: (val) {
                      if (val) setDlgState(() => bossCount = 2);
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade800,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                final dropped = await ref.read(spawnProvider.notifier).dropEventBoss(
                      campusId: widget.activeCampusId,
                      count: bossCount,
                      customTitle: titleCtrl.text.trim(),
                    );
                // Tự động phát thông báo khẩn toàn trường
                final campusName = widget.activeCampusId == 'quang_trung' ? '03 Quang Trung' : '120 Hoàng Minh Thảo';
                await ref.read(broadcastProvider.notifier).publishBroadcast(
                      title: 'SỰ KIỆN CÒ BOSS XUẤT HIỆN!',
                      message: '🔥 $bossCount Cò Trùm Sử Thi đã xuất hiện tại $campusName! Các bạn hãy mở radar đến bắt ngay!',
                      type: 'event',
                      campusId: widget.activeCampusId,
                      durationMinutes: 60,
                    );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.green.shade800,
                      content: Text('Đã thả thành công ${dropped.length} Cò Boss và phát thông báo toàn trường!'),
                    ),
                  );
                }
              },
              child: const Text('Thả Ngay'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBroadcastDialog(BuildContext context) {
    final titleCtrl = TextEditingController(text: 'Thông báo từ Ban Quản Trị DTU');
    final msgCtrl = TextEditingController();
    String selectedType = 'urgent';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.campaign_rounded, color: Colors.red, size: 24),
              SizedBox(width: 8),
              Text('Phát Thông Báo Khẩn Cấp', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nội dung sẽ lập tức hiển thị dưới dạng Banner trên màn hình của tất cả sinh viên đang online:',
                style: TextStyle(fontSize: 12, color: GameColors.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Tiêu đề thông báo',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Nhập nội dung thông điệp...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Khẩn cấp (Đỏ)'),
                    selected: selectedType == 'urgent',
                    onSelected: (val) {
                      if (val) setDlgState(() => selectedType = 'urgent');
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Sự kiện (Cam)'),
                    selected: selectedType == 'event',
                    onSelected: (val) {
                      if (val) setDlgState(() => selectedType = 'event');
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                if (msgCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await ref.read(broadcastProvider.notifier).publishBroadcast(
                      title: titleCtrl.text.trim(),
                      message: msgCtrl.text.trim(),
                      type: selectedType,
                      durationMinutes: 45,
                    );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã phát thông báo khẩn cấp toàn trường!')),
                  );
                }
              },
              child: const Text('Phát Thông Báo'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final presence = ref.watch(onlinePresenceProvider);
    final happyHour = ref.watch(happyHourProvider);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
                      color: Colors.indigo.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.dashboard_customize_rounded, color: Colors.indigo, size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trung Tâm Vận Hành Realtime (LiveOps)',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Giám sát CCU, điều khiển Giờ Vàng và thả Cò Boss',
                          style: TextStyle(fontSize: 12, color: GameColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Làm mới',
                    onPressed: () {
                      _fetchStats();
                      ref.read(spawnProvider.notifier).loadSpawns();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. CCU Stats Card (Realtime Người chơi)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.indigo.shade900, Colors.indigo.shade700],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.indigo.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.greenAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'NGƯỜI CHƠI TRỰC TUYẾN (CCU REALTIME)',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Tổng: ${presence.count} CCU',
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('03 Quang Trung', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                const SizedBox(height: 2),
                                Text(
                                  '${presence.quangTrungCount} sinh viên',
                                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('120 Hoàng Minh Thảo', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                const SizedBox(height: 2),
                                Text(
                                  '${presence.hoangMinhThaoCount} sinh viên',
                                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Chế độ Giờ Vàng (Happy Hour) Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: happyHour.isHappyHour ? Colors.amber.shade50 : GameColors.cardMuted,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: happyHour.isHappyHour ? Colors.amber.shade700 : GameColors.border,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bolt_rounded,
                          color: happyHour.isHappyHour ? Colors.amber.shade900 : Colors.grey,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chế độ Giờ Vàng: ${happyHour.isHappyHour ? "ĐANG BẬT" : "ĐANG TẮT"}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: happyHour.isHappyHour ? Colors.amber.shade900 : GameColors.text,
                                ),
                              ),
                              Text(
                                happyHour.statusText,
                                style: const TextStyle(fontSize: 11.5, color: GameColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: happyHour.overrideMode == 'auto' ? Colors.white : null,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () {
                              ref.read(happyHourProvider.notifier).setOverrideMode('auto');
                            },
                            child: const Text('Tự Động (12h & 16h)', style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: happyHour.overrideMode == 'force_on' ? Colors.amber.shade800 : Colors.amber.shade100,
                              foregroundColor: happyHour.overrideMode == 'force_on' ? Colors.white : Colors.amber.shade900,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () {
                              ref.read(happyHourProvider.notifier).setOverrideMode('force_on');
                            },
                            child: const Text('Ép BẬT', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: happyHour.overrideMode == 'force_off' ? Colors.red.shade800 : Colors.grey.shade200,
                              foregroundColor: happyHour.overrideMode == 'force_off' ? Colors.white : Colors.black87,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () {
                              ref.read(happyHourProvider.notifier).setOverrideMode('force_off');
                            },
                            child: const Text('Ép TẮT', style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Catch Analytics Hôm Nay
              const Text(
                'Thống Kê Bắt Cò Hôm Nay (Catch Analytics)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              if (_isLoadingStats)
                const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
              else ...[
                Row(
                  children: [
                    _buildStatPill('Tổng bắt', '${_catchStats?['total_today'] ?? 0}', Colors.teal),
                    const SizedBox(width: 8),
                    _buildStatPill('Phổ thông', '${_catchStats?['common_today'] ?? 0}', Colors.grey.shade700),
                    const SizedBox(width: 8),
                    _buildStatPill('Hiếm', '${_catchStats?['rare_today'] ?? 0}', Colors.blue.shade700),
                    const SizedBox(width: 8),
                    _buildStatPill('Rất hiếm', '${_catchStats?['very_rare_today'] ?? 0}', Colors.purple.shade700),
                    const SizedBox(width: 8),
                    _buildStatPill('Sử thi', '${_catchStats?['boss_today'] ?? 0}', Colors.amber.shade800),
                  ],
                ),
              ],
              const SizedBox(height: 16),

              // 4. Quick Actions
              const Text(
                'Công Cụ Điều Khiển Nhanh',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.military_tech_rounded, size: 18),
                      label: const Text('Thả Cò Boss Tối Nay', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: () => _showDropBossDialog(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.campaign_rounded, size: 18),
                      label: const Text('Phát Thông Báo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: () => _showBroadcastDialog(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Toggles: God Mode & Heatmap
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _isGodMode = !_isGodMode);
                        widget.onToggleGodMode(_isGodMode);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: _isGodMode ? Colors.purple.shade50 : GameColors.cardMuted,
                          border: Border.all(
                            color: _isGodMode ? Colors.purple : GameColors.border,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isGodMode ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                              color: _isGodMode ? Colors.purple : Colors.grey,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _isGodMode ? 'Radar: TOÀN CẢNH' : 'Radar: 5M THƯỜNG',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _isGodMode ? Colors.purple.shade800 : GameColors.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _isHeatmapVisible = !_isHeatmapVisible);
                        widget.onToggleHeatmap(_isHeatmapVisible);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: _isHeatmapVisible ? Colors.orange.shade50 : GameColors.cardMuted,
                          border: Border.all(
                            color: _isHeatmapVisible ? Colors.orange.shade800 : GameColors.border,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isHeatmapVisible ? Icons.local_fire_department_rounded : Icons.whatshot_outlined,
                              color: _isHeatmapVisible ? Colors.orange.shade800 : Colors.grey,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _isHeatmapVisible ? 'Nhiệt: ĐANG BẬT' : 'Nhiệt: ĐANG TẮT',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _isHeatmapVisible ? Colors.orange.shade900 : GameColors.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Nút xem Hộp Thư Phản Hồi Sinh Viên
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.indigo.shade800,
                    side: BorderSide(color: Colors.indigo.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.mark_email_unread_rounded, size: 18),
                  label: const Text(
                    'Xem Hộp Thư Phản Hồi Sinh Viên',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (_) => const SizedBox(
                        height: 600,
                        child: AdminFeedbackManagementSheet(),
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

  Widget _buildStatPill(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 14)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

