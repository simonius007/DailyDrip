import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/format.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/settings_store.dart';
import '../data/water_data.dart';
import '../logic/achievements.dart';
import '../logic/goal_calculator.dart';
import '../logic/stats.dart';
import '../services/notification_service.dart';
import '../services/widget_service.dart';

/// Werden in `main()` mit echten Instanzen überschrieben.
final repositoryProvider = Provider<WaterRepository>((ref) => throw UnimplementedError());
final settingsStoreProvider = Provider<SettingsStore>((ref) => throw UnimplementedError());
final initialDataProvider = Provider<WaterData>((ref) => WaterData.empty);

// ---------------------------------------------------------------------------
// Einstellungen
// ---------------------------------------------------------------------------

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(settingsStoreProvider).load();

  Future<void> update(AppSettings Function(AppSettings s) change) async {
    final before = state;
    state = change(state);
    await ref.read(settingsStoreProvider).save(state);

    final goalBefore = GoalCalculator.forSettings(before);
    final goalAfter = GoalCalculator.forSettings(state);
    final data = ref.read(waterDataProvider.notifier);
    if (goalBefore != goalAfter) {
      await data.recordGoal(goalAfter);
    } else {
      await data.syncSideEffects();
    }
  }

  Future<void> replace(AppSettings s) => update((_) => s);
}

final currentGoalProvider = Provider<int>((ref) => GoalCalculator.forSettings(ref.watch(settingsProvider)));

// ---------------------------------------------------------------------------
// Aktueller Tag (wechselt automatisch um Mitternacht)
// ---------------------------------------------------------------------------

final currentDayProvider = NotifierProvider<CurrentDayNotifier, DateTime>(CurrentDayNotifier.new);

class CurrentDayNotifier extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    _schedule();
    return startOfDay(DateTime.now());
  }

  void _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final next = addDays(startOfDay(now), 1);
    _timer = Timer(next.difference(now) + const Duration(seconds: 1), () {
      state = startOfDay(DateTime.now());
      _schedule();
    });
  }

  void refresh() {
    final today = startOfDay(DateTime.now());
    if (today != state) state = today;
  }
}

// ---------------------------------------------------------------------------
// Trinkdaten
// ---------------------------------------------------------------------------

final waterDataProvider = NotifierProvider<WaterDataNotifier, WaterData>(WaterDataNotifier.new);

class WaterDataNotifier extends Notifier<WaterData> {
  WaterRepository get _repo => ref.read(repositoryProvider);

  @override
  WaterData build() => ref.read(initialDataProvider);

  Future<void> reload() async {
    state = await _repo.loadAll();
  }

  Future<void> _changed() async {
    await reload();
    await syncSideEffects();
  }

  /// Benachrichtigungen und Widget an den aktuellen Stand anpassen.
  Future<void> syncSideEffects() async {
    final settings = ref.read(settingsProvider);
    await Future.wait([NotificationService.reschedule(settings, state), WidgetService.update(settings, state)]);
  }

  Future<DrinkEntry> add(int ml, {DateTime? time, String typeId = 'water'}) async {
    final entry = DrinkEntry(id: const Uuid().v4(), time: time ?? DateTime.now(), amountMl: ml, typeId: typeId);
    await _ensureGoalRecorded();
    await _repo.upsertEntry(entry);
    await _changed();
    return entry;
  }

  Future<void> updateEntry(DrinkEntry e) async {
    await _repo.upsertEntry(e);
    await _changed();
  }

  Future<void> delete(DrinkEntry e) async {
    await _repo.deleteEntry(e.id);
    await _changed();
  }

  Future<void> restore(DrinkEntry e) async {
    await _repo.upsertEntry(e);
    await _changed();
  }

  Future<void> toggleBoost(DateTime day, BoostKind kind) async {
    final key = dayKey(day);
    final active = state.boostsOn(key).containsKey(kind);
    await _repo.setBoost(key, kind, active ? null : ref.read(settingsProvider).boostMl);
    await _changed();
  }

  /// Merkt sich das ab heute gültige Ziel, damit alte Tage ihr damaliges Ziel behalten.
  Future<void> recordGoal(int goal) async {
    await _repo.setGoal(dayKey(DateTime.now()), goal);
    await _changed();
  }

  Future<void> _ensureGoalRecorded() async {
    if (state.goalHistory.isEmpty) {
      await _repo.setGoal(dayKey(DateTime.now()), ref.read(currentGoalProvider));
    }
  }

  Future<int> importData(WaterData data, {required bool replace}) async {
    final added = await _repo.importData(data, replace: replace);
    await _changed();
    return added;
  }

  Future<void> deleteAll() async {
    await _repo.deleteAll();
    await _changed();
  }
}

// ---------------------------------------------------------------------------
// Abgeleitete Werte
// ---------------------------------------------------------------------------

class TodaySummary {
  const TodaySummary({
    required this.day,
    required this.entries,
    required this.total,
    required this.goal,
    required this.baseGoal,
    required this.boosts,
    required this.expected,
  });

  final DateTime day;
  final List<DrinkEntry> entries;
  final int total;
  final int goal;
  final int baseGoal;
  final Map<BoostKind, int> boosts;
  final int expected;

  double get progress => goal <= 0 ? 0 : total / goal;
  int get remaining => (goal - total).clamp(0, 1 << 30);
  bool get reached => total >= goal && goal > 0;
}

final todayProvider = Provider<TodaySummary>((ref) {
  final data = ref.watch(waterDataProvider);
  final settings = ref.watch(settingsProvider);
  final goal = ref.watch(currentGoalProvider);
  final day = ref.watch(currentDayProvider);
  final key = dayKey(day);
  final dayGoal = data.goalOn(key, goal);
  return TodaySummary(
    day: day,
    entries: data.entriesOn(key).reversed.toList(),
    total: data.totalOn(key),
    goal: dayGoal,
    baseGoal: data.baseGoalOn(key, goal),
    boosts: data.boostsOn(key),
    expected: Stats.expectedByNow(
      now: DateTime.now(),
      goal: dayGoal,
      wakeMinutes: settings.wakeMinutes,
      sleepMinutes: settings.sleepMinutes,
    ),
  );
});

final statsProvider = Provider<Stats>((ref) {
  return Stats(ref.watch(waterDataProvider), ref.watch(currentGoalProvider), ref.watch(currentDayProvider));
});

final streakProvider = Provider<StreakInfo>((ref) => ref.watch(statsProvider).streaks());

final achievementContextProvider = Provider<AchievementContext>((ref) {
  return AchievementContext(
    ref.watch(waterDataProvider),
    ref.watch(currentGoalProvider),
    ref.watch(currentDayProvider),
  );
});
