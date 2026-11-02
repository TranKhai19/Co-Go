import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/game_colors.dart';
import '../../logic/providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';

/// Reusable building blocks for the "Cò Go DTU" design system.

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color color;
  final double radius;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color = GameColors.card,
    this.radius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: GameColors.softShadow(),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Filled red pill button ("Button Chính").
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1 : 0.55,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: GameColors.primaryGradient,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: GameColors.primary.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(height / 2),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined red pill button ("Button Phụ").
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 6),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// Small rarity pill: "Thường", "Hiếm", "Rất hiếm", "Sử thi".
class RarityChip extends StatelessWidget {
  final String? rarity;
  final bool filled;
  final double fontSize;

  const RarityChip({super.key, this.rarity, this.filled = true, this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    final color = GameColors.getRarityColor(rarity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        GameColors.getRarityLabel(rarity),
        style: TextStyle(
          color: filled ? Colors.white : color,
          fontWeight: FontWeight.w700,
          fontSize: fontSize,
        ),
      ),
    );
  }
}

/// Pastel rounded tile showing a Cò sprite (Home / Collection / Map list).
class CoSpriteTile extends StatelessWidget {
  final String asset;
  final String? rarity;
  final double size;
  final bool locked;

  const CoSpriteTile({
    super.key,
    required this.asset,
    this.rarity,
    this.size = 72,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.flutter_dash, color: GameColors.textHint),
    );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: locked ? GameColors.cardMuted : GameColors.getRarityTint(rarity),
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: locked
          ? ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.2, 0.2, 0.2, 0, 40, //
                0.2, 0.2, 0.2, 0, 40, //
                0.2, 0.2, 0.2, 0, 40, //
                0, 0, 0, 0.6, 0,
              ]),
              child: image,
            )
          : image,
    );
  }
}

/// "Title ........ Xem tất cả >" row.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: GameColors.text,
            ),
          ),
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Row(
              children: [
                Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: GameColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: GameColors.textMuted),
              ],
            ),
          ),
      ],
    );
  }
}

/// Round white icon button floating over maps / images.
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color background;
  final double size;
  final String? tooltip;

  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.color = GameColors.text,
    this.background = Colors.white,
    this.size = 44,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final btn = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        boxShadow: GameColors.softShadow(0.12),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icon, color: color, size: size * 0.48),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: btn) : btn;
  }
}

/// Points / coin pill shown in headers.
class CoinBadge extends StatelessWidget {
  final int value;
  final IconData icon;

  const CoinBadge({super.key, required this.value, this.icon = Icons.monetization_on_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: GameColors.softShadow(0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: GameColors.accent, size: 20),
          const SizedBox(width: 4),
          Text(
            '$value',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: GameColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared sign-out confirmation used by Profile / Map.
Future<void> showSignOutDialog(BuildContext context, WidgetRef ref) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.logout_rounded, color: GameColors.primary),
          SizedBox(width: 8),
          Text('Đăng xuất'),
        ],
      ),
      content: const Text(
        'Bạn có chắc chắn muốn đăng xuất tài khoản sinh viên DTU khỏi ứng dụng?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Hủy', style: TextStyle(color: GameColors.textMuted)),
        ),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(ctx);
            await ref.read(authProvider.notifier).signOut();
            if (context.mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            }
          },
          child: const Text('Đăng xuất'),
        ),
      ],
    ),
  );
}

/// Reusable Mascot with automatic graceful fallback if the asset is missing/pending reload.
class AppMascot extends StatelessWidget {
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  const AppMascot({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/mascot/co_mascot.png',
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFFFFE6E8),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.flutter_dash,
            color: GameColors.primary,
            size: (width != null && height != null)
                ? (width! * 0.55).clamp(16.0, 48.0)
                : 28.0,
          ),
        );
      },
    );
  }
}

/// Official App Logo of "Cò Go DTU"
class AppLogo extends StatelessWidget {
  final double? width;
  final double? height;
  final BoxFit fit;

  const AppLogo({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo/co_go_logo_square.png',
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/logo/co_go_logo.png',
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => const AppMascot(),
      ),
    );
  }
}
