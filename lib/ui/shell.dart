import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/achievements.dart';
import '../services/notification_service.dart';
import '../services/quick_add.dart';
import '../services/update_service.dart';
import '../state/providers.dart';
import 'achievements/achievements_screen.dart';
import 'common.dart';
import 'settings/settings_screen.dart';
import 'stats/stats_screen.dart';
import 'today/today_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> with WidgetsBindingObserver {
  int _index = 0;
  bool _checkingAchievements = false;

  static const _pages = [TodayScreen(), StatsScreen(), AchievementsScreen(), SettingsScreen()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.onDataChangedInForeground = _refresh;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(waterDataProvider.notifier).syncSideEffects();
      _checkAchievements();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    NotificationService.onDataChangedInForeground = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  /// Daten neu laden – z. B. nach „+250 ml" aus der Benachrichtigung oder dem Widget.
  Future<void> _refresh() async {
    ref.read(currentDayProvider.notifier).refresh();
    await QuickAdd.drainWidgetQueue();
    final notifier = ref.read(waterDataProvider.notifier);
    await notifier.reload();
    await notifier.syncSideEffects();
  }

  Future<void> _checkAchievements() async {
    if (_checkingAchievements || !mounted) return;
    _checkingAchievements = true;
    try {
      final ctx = ref.read(achievementContextProvider);
      final settings = ref.read(settingsProvider);
      final newly = Achievement.all
          .where((a) => a.unlocked(ctx) && !settings.unlockedAchievements.contains(a.id))
          .toList();
      if (newly.isEmpty) return;
      await ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(unlockedAchievements: {...s.unlockedAchievements, ...newly.map((a) => a.id)}));
      if (!mounted) return;
      haptic(ref, strong: true);
      await showUnlockedDialog(context, newly);
    } finally {
      _checkingAchievements = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(waterDataProvider, (prev, next) {
      if (prev != null && !identical(prev, next)) {
        Future.delayed(const Duration(milliseconds: 900), _checkAchievements);
      }
    });

    return Scaffold(
      extendBody: true,
      body: AmbientBackground(
        child: Stack(
          children: [
            for (var i = 0; i < _pages.length; i++)
              IgnorePointer(
                ignoring: i != _index,
                // Die Überblend-Animation läuft außerhalb von TickerMode,
                // sonst würde sie für die verlassene Seite einfrieren.
                child: AnimatedOpacity(
                  opacity: i == _index ? 1 : 0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                  child: AnimatedScale(
                    scale: i == _index ? 1 : 0.97,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    child: TickerMode(enabled: i == _index, child: _pages[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          haptic(ref);
          setState(() => _index = i);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.water_drop_outlined),
            selectedIcon: Icon(Icons.water_drop_rounded),
            label: 'Heute',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Statistik',
          ),
          const NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events_rounded),
            label: 'Erfolge',
          ),
          NavigationDestination(
            // Punkt am Tab, wenn auf GitHub eine neue Version liegt
            icon: Badge(
              isLabelVisible: ref.watch(updateProvider).value?.available ?? false,
              child: const Icon(Icons.settings_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: ref.watch(updateProvider).value?.available ?? false,
              child: const Icon(Icons.settings_rounded),
            ),
            label: 'Mehr',
          ),
        ],
      ),
    );
  }
}
