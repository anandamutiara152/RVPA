import 'package:flutter/material.dart';

import '../widgets/bottom_nav.dart';
import 'analysis/analysis_tab.dart';
import 'collection/collection_screen.dart';
import 'diary/skin_diary_screen.dart';
import 'home/home_screen.dart';
import 'profile/profile_screen.dart';

/// Kerangka utama setelah login: 5 tab dengan bottom navigation.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static const int homeTab = 0;
  static const int collectionTab = 1;
  static const int analysisTab = 2;
  static const int diaryTab = 3;
  static const int profileTab = 4;

  /// Tab yang sedang aktif. Bisa diubah dari halaman mana pun,
  /// termasuk halaman yang dibuka di atas shell.
  static final ValueNotifier<int> currentTab = ValueNotifier<int>(homeTab);

  /// Pindah tab, misalnya `MainShell.goTo(context, MainShell.collectionTab)`.
  /// Halaman yang terbuka di atas shell ditutup dulu.
  static void goTo(BuildContext context, int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    currentTab.value = index;
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  void initState() {
    super.initState();
    MainShell.currentTab.value = MainShell.homeTab;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MainShell.currentTab,
      builder: (context, index, _) => Scaffold(
        // IndexedStack menjaga isi tiap tab tetap tersimpan saat berpindah
        body: IndexedStack(
          index: index,
          children: const [
            HomeScreen(),
            CollectionScreen(),
            AnalysisTab(),
            SkinDiaryScreen(),
            ProfileScreen(),
          ],
        ),
        bottomNavigationBar: RvpaBottomNav(
          currentIndex: index,
          onTap: (i) => MainShell.currentTab.value = i,
        ),
      ),
    );
  }
}
