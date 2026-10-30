import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Index of the selected bottom-navigation tab.
/// 0 Home · 1 Bản đồ · 2 Mini game · 3 Kho · 4 Cá nhân
final navIndexProvider = StateProvider<int>((ref) => 0);

class NavTab {
  static const home = 0;
  static const map = 1;
  static const minigame = 2;
  static const rewards = 3;
  static const profile = 4;
}
