import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/game_colors.dart';
import '../../../data/models/co_type.dart';
import '../../../logic/providers/nav_provider.dart';
import '../../widgets/ui_kit.dart';

/// Màn hình Chi tiết Cò (Mockup #10)
class CoDetailScreen extends ConsumerStatefulWidget {
  final CoType coType;
  final bool isUnlocked;

  const CoDetailScreen({
    super.key,
    required this.coType,
    this.isUnlocked = true,
  });

  @override
  ConsumerState<CoDetailScreen> createState() => _CoDetailScreenState();
}

class _CoDetailScreenState extends ConsumerState<CoDetailScreen> {
  bool _isFavorite = false;

  @override
  Widget build(BuildContext context) {
    final co = widget.coType;
    final isUnlocked = widget.isUnlocked;

    return Scaffold(
      backgroundColor: GameColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  Text(
                    isUnlocked ? co.name : 'Chưa mở khóa',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: GameColors.text,
                    ),
                  ),
                  CircleIconButton(
                    icon: _isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isFavorite ? GameColors.primary : GameColors.text,
                    onTap: () {
                      setState(() => _isFavorite = !_isFavorite);
                    },
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  // Big Cò Card
                  Container(
                    height: 250,
                    decoration: BoxDecoration(
                      color: isUnlocked
                          ? GameColors.getRarityTint(co.rarity)
                          : GameColors.cardMuted,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: GameColors.softShadow(0.08),
                    ),
                    child: Center(
                      child: isUnlocked
                          ? Image.asset(
                              co.spriteAsset,
                              height: 200,
                              fit: BoxFit.contain,
                            )
                          : ColorFiltered(
                              colorFilter: const ColorFilter.matrix(<double>[
                                0.2, 0.2, 0.2, 0, 40,
                                0.2, 0.2, 0.2, 0, 40,
                                0.2, 0.2, 0.2, 0, 40,
                                0, 0, 0, 0.5, 0,
                              ]),
                              child: Image.asset(
                                co.spriteAsset,
                                height: 180,
                                fit: BoxFit.contain,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Title & CP Row
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                isUnlocked ? co.name : '???',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: GameColors.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            RarityChip(rarity: co.rarity),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.flash_on_rounded,
                                color: GameColors.accent, size: 18),
                            const SizedBox(width: 4),
                            Text(
                              'CP ${co.cp}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: GameColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '• ${co.titleVi}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: GameColors.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          isUnlocked
                              ? co.description
                              : 'Bạn chưa bắt được loài Cò này. Hãy di chuyển quanh các khuôn viên Duy Tân để tìm kiếm và giải mã thông tin!',
                          style: const TextStyle(
                            fontSize: 14,
                            color: GameColors.textMuted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Attributes Section
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Thuộc tính',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: GameColors.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: co.attributes.map((attr) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: GameColors.cardMuted,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: GameColors.border),
                              ),
                              child: Text(
                                attr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: GameColors.text,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Campus Appearance Hint
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: GameColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.location_on_rounded,
                              color: GameColors.primary, size: 24),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Khu vực xuất hiện',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Thư viện số, Giảng đường A & Căn-tin DTU',
                                style: TextStyle(
                                    color: GameColors.textMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Action Button: Go to Map
                  PrimaryButton(
                    label: 'Tìm bắt trên bản đồ',
                    icon: Icons.map_rounded,
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      ref.read(navIndexProvider.notifier).state = NavTab.map;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
