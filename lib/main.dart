import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/supabase_client.dart';
import 'core/constants/game_colors.dart';
import 'presentation/screens/map/map_screen.dart';
import 'presentation/screens/rewards/reward_screen.dart';
import 'presentation/screens/auth/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
      title: 'Bắt Cò DTU',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GameColors.background,
        colorScheme: ColorScheme.dark(
          primary: GameColors.dtuPrimary,
          secondary: GameColors.dtuSecondary,
          surface: GameColors.surface,
          error: GameColors.warningRed,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: GameColors.surface,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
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

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    MapScreen(),
    RewardScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.white10, width: 0.5),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: GameColors.surface,
          indicatorColor: GameColors.dtuPrimary.withOpacity(0.3),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon:
                  Icon(Icons.map_rounded, color: GameColors.dtuSecondary),
              label: 'Bản Đồ Bắt Cò',
            ),
            NavigationDestination(
              icon: Icon(Icons.card_giftcard_outlined),
              selectedIcon: Icon(Icons.card_giftcard_rounded,
                  color: GameColors.dtuSecondary),
              label: 'Đổi Quà & Vouchers',
            ),
          ],
        ),
      ),
    );
  }
}
