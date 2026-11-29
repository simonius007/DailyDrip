import '../core/format.dart';
import 'models.dart';

/// Unveränderlicher Schnappschuss aller gespeicherten Trinkdaten.
class WaterData {
  WaterData({
    required List<DrinkEntry> entries,
    required List<GoalChange> goalHistory,
    required Map<String, Map<BoostKind, int>> boosts,
  }) : entries = List.unmodifiable([...entries]..sort((a, b) => a.time.compareTo(b.time))),
       goalHistory = List.unmodifiable([...goalHistory]..sort((a, b) => a.day.compareTo(b.day))),
       boosts = Map.unmodifiable(boosts) {
    for (final e in this.entries) {
      (_byDay[dayKey(e.time)] ??= []).add(e);
    }
  }

  static final empty = WaterData(entries: const [], goalHistory: const [], boosts: const {});

  final List<DrinkEntry> entries;
  final List<GoalChange> goalHistory;
  final Map<String, Map<BoostKind, int>> boosts;
  final Map<String, List<DrinkEntry>> _byDay = {};

  List<DrinkEntry> entriesOn(String day) => _byDay[day] ?? const [];

  int totalOn(String day) => entriesOn(day).fold(0, (s, e) => s + e.effectiveMl);

  Map<BoostKind, int> boostsOn(String day) => boosts[day] ?? const {};

  int boostTotalOn(String day) => boostsOn(day).values.fold(0, (a, b) => a + b);

  /// Grundziel, das an [day] gültig war (ohne Sport/Hitze-Zuschlag).
  int baseGoalOn(String day, int currentGoal) {
    if (goalHistory.isEmpty) return currentGoal;
    GoalChange? match;
    for (final g in goalHistory) {
      if (g.day.compareTo(day) <= 0) {
        match = g;
      } else {
        break;
      }
    }
    return (match ?? goalHistory.first).goalMl;
  }

  /// Tagesziel inkl. Zuschlägen.
  int goalOn(String day, int currentGoal) => baseGoalOn(day, currentGoal) + boostTotalOn(day);

  DateTime? get firstDay => entries.isEmpty ? null : startOfDay(entries.first.time);

  DrinkEntry? lastEntryOn(String day) {
    final list = entriesOn(day);
    return list.isEmpty ? null : list.last;
  }

  /// Menge des zuletzt eingetragenen Getränks – Vorauswahl für Widget,
  /// Benachrichtigung und Tipp auf die Kugel.
  int get lastAmountMl => entries.isEmpty ? defaultQuickMl : entries.last.amountMl;

  static const defaultQuickMl = 330;

  int get totalAllTime => entries.fold(0, (s, e) => s + e.effectiveMl);

  Iterable<String> get daysWithEntries => _byDay.keys;
}
