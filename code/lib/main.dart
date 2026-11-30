import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/supabase_client.dart';
import 'core/constants/game_colors.dart';
import 'core/theme/app_theme.dart';
import 'logic/providers/location_provider.dart';
import 'logic/providers/nav_provider.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/map/map_screen.dart';
import 'presentation/screens/minigame/minigame_hub_screen.dart';
import 'presentation/screens/profile/profile_screen.dart';
import 'presentation/screens/rewards/reward_screen.dart';
import 'presentation/screens/auth/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));

  // Initialize Supabase (with graceful offline fallback)
  await SupabaseService.initialize();

  runApp(
    const ProviderScope(
      child: BatCoDTUApp(),
    ),
  );
}

class BatCoDTUApp extends StatelessWidget {
  const BatCoDTUApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cò Go DTU',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // Tự động đăng nhập nếu đã lưu phiên (Session) hợp lệ từ Supabase
      home: SupabaseService.client?.auth.currentSession != null
          ? const MainNavigationScreen()
          : const LoginScreen(),
      onGenerateRoute: (settings) {
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SupabaseService.client?.auth.currentSession != null
              ? const MainNavigationScreen()
              : const LoginScreen(),
        );
      },
    );
  }
}

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen>
    with WidgetsBindingObserver {
  static const List<Widget> _screens = [
    HomeScreen(),
    MapScreen(),
    MinigameHubScreen(),
    RewardScreen(),
    ProfileScreen(),
  ];

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.map_outlined, Icons.map_rounded, 'Bản đồ'),
    (Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'Mini game'),
    (Icons.card_giftcard_outlined, Icons.card_giftcard_rounded, 'Kho'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Cá nhân'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Ứng dụng xuống background: tạm dừng GPS để tiết kiệm pin
      ref.read(locationProvider.notifier).pauseLocation();
    } else if (state == AppLifecycleState.resumed) {
      // Ứng dụng quay lại foreground: kích hoạt lại GPS nếu ở tab Bản đồ/Minigame
      // hoặc khi chưa có GPS fix (ví dụ người dùng vừa vào Cài đặt bật quyền rồi quay lại).
      final currentIndex = ref.read(navIndexProvider);
      final hasFix = ref.read(locationProvider).hasRealGpsFix;
      if (currentIndex == 1 || currentIndex == 2 || !hasFix) {
        ref.read(locationProvider.notifier).resumeLocation();
      }
    }
  }

  void _onTabTapped(int index) {
    HapticFeedback.selectionClick();
    ref.read(navIndexProvider.notifier).state = index;
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(navIndexProvider);

    // Đồng bộ trạng thái GPS mọi lúc chuyển tab (dù từ bottom bar hay từ Home/Collection/Leaderboard)
    ref.listen<int>(navIndexProvider, (previous, next) {
      if (next == 1 || next == 2) {
        ref.read(locationProvider.notifier).resumeLocation();
      } else {
        ref.read(locationProvider.notifier).pauseLocation();
      }
    });

    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: GameColors.softShadow(0.08),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            child: Row(
              children: List.generate(_items.length, (i) {
                final item = _items[i];
                final selected = i == currentIndex;
                return Expanded(
                  child: _NavItem(
                    icon: selected ? item.$2 : item.$1,
                    label: item.$3,
                    selected: selected,
                    onTap: () => _onTabTapped(i),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? GameColors.primary : GameColors.textHint;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? GameColors.primary.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
