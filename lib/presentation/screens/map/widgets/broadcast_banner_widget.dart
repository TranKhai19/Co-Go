import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../logic/providers/broadcast_provider.dart';

class BroadcastBannerWidget extends ConsumerWidget {
  const BroadcastBannerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final broadcastState = ref.watch(broadcastProvider);
    final msg = broadcastState.activeMessage;

    if (!broadcastState.hasActiveBanner || msg == null) {
      return const SizedBox.shrink();
    }

    final isUrgent = msg.type == 'urgent';
    final isEvent = msg.type == 'event';

    final gradientColors = isUrgent
        ? [const Color(0xFFB71C1C), const Color(0xFFE53935)]
        : isEvent
            ? [const Color(0xFFE65100), const Color(0xFFFFA000)]
            : [const Color(0xFF0D47A1), const Color(0xFF1976D2)];

    final icon = isUrgent
        ? Icons.campaign_rounded
        : isEvent
            ? Icons.military_tech_rounded
            : Icons.info_rounded;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            msg.title.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isUrgent ? 'KHẨN CẤP' : (isEvent ? 'SỰ KIỆN' : 'TIN TỨC'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      msg.message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Đóng',
                onPressed: () {
                  ref.read(broadcastProvider.notifier).dismissLocally();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

