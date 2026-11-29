import 'dart:math' as math;

import '../core/format.dart';
import '../data/water_data.dart';

class DayStat {
  const DayStat({required this.day, required this.total, required this.goal});
  final DateTime day;
  final int total;
  final int goal;

  bool get reached => goal > 0 && total >= goal;
  double get progress => goal <= 0 ? 0 : total / goal;
}

class StreakInfo {
  const StreakInfo({required this.current, required this.longest});
  final int current;
  final int longest;
}

class PeriodSummary {
  const PeriodSummary({
    required this.days,
    required this.total,
    required this.average,
    required this.reachedDays,
    required this.countedDays,
    required this.best,
  });

  final List<DayStat> days;
  final int total;
  final int average;
  final int reachedDays;
  final int countedDays;
  final DayStat? best;

  double get successRate => countedDays == 0 ? 0 : reachedDays / countedDays;
}

class Stats {
  Stats(this.data, this.currentGoal, this.today);

  final WaterData data;
  final int currentGoal;
  final DateTime today;

  DayStat dayStat(DateTime day) {
    final key = dayKey(day);
    return DayStat(day: startOfDay(day), total: data.totalOn(key), goal: data.goalOn(key, currentGoal));
  }

  /// Tagesstatistiken von [from] bis einschließlich [to].
  List<DayStat> range(DateTime from, DateTime to) {
    final result = <DayStat>[];
    var d = startOfDay(from);
    final end = startOfDay(to);
    while (!d.isAfter(end)) {
      result.add(dayStat(d));
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return result;
  }

  /// Zusammenfassung; zukünftige Tage und Tage vor dem ersten Eintrag zählen
  /// nicht in Durchschnitt und Erfolgsquote.
  PeriodSummary summarize(DateTime from, DateTime to) {
    final days = range(from, to);
    final first = data.firstDay;
    final todayStart = startOfDay(today);
    final counted = days.where((d) => !d.day.isAfter(todayStart) && first != null && !d.day.isBefore(first)).toList();
    // Der heutige Tag zählt in die Quote nur, wenn er schon erreicht ist.
    final rateDays = counted.where((d) => d.day.isBefore(todayStart) || d.reached).toList();
    final total = counted.fold(0, (s, d) => s + d.total);
    DayStat? best;
    for (final d in counted) {
      if (d.total > 0 && (best == null || d.total > best.total)) best = d;
    }
    return PeriodSummary(
      days: days,
      total: total,
      average: counted.isEmpty ? 0 : (total / counted.length).round(),
      reachedDays: rateDays.where((d) => d.reached).length,
      countedDays: rateDays.length,
      best: best,
    );
  }

  StreakInfo streaks() {
    final first = data.firstDay;
    if (first == null) return const StreakInfo(current: 0, longest: 0);
    final todayStart = startOfDay(today);

    // Aktuelle Serie: heute zählt, wenn erreicht – sonst bricht er sie (noch) nicht.
    var current = 0;
    var d = todayStart;
    if (!dayStat(d).reached) d = addDays(d, -1);
    while (!d.isBefore(first) && dayStat(d).reached) {
      current++;
      d = DateTime(d.year, d.month, d.day - 1);
    }

    var longest = 0;
    var run = 0;
    for (final s in range(first, todayStart)) {
      if (s.reached) {
        run++;
        longest = math.max(longest, run);
      } else {
        run = 0;
      }
    }
    return StreakInfo(current: current, longest: math.max(longest, current));
  }

  /// Durchschnittliche Menge pro Stunde (0–23) im Zeitraum, bezogen auf Tage mit Einträgen.
  List<double> hourlyAverage(DateTime from, DateTime to) {
    final buckets = List<double>.filled(24, 0);
    var activeDays = 0;
    for (final d in range(from, to)) {
      final list = data.entriesOn(dayKey(d.day));
      if (list.isEmpty) continue;
      activeDays++;
      for (final e in list) {
        buckets[e.time.hour] += e.effectiveMl;
      }
    }
    if (activeDays == 0) return buckets;
    return buckets.map((b) => b / activeDays).toList();
  }

  /// Durchschnitt je Wochentag (Mo=0) über alle bisherigen Tage.
  List<double> weekdayAverage() {
    final sums = List<double>.filled(7, 0);
    final counts = List<int>.filled(7, 0);
    final first = data.firstDay;
    if (first == null) return sums;
    for (final d in range(first, today)) {
      sums[d.day.weekday - 1] += d.total;
      counts[d.day.weekday - 1]++;
    }
    return List.generate(7, (i) => counts[i] == 0 ? 0 : sums[i] / counts[i]);
  }

  /// Erwartete Menge zum Zeitpunkt [now], wenn gleichmäßig zwischen Aufstehen und
  /// Schlafengehen (minus 1 h Puffer) getrunken wird.
  static int expectedByNow({
    required DateTime now,
    required int goal,
    required int wakeMinutes,
    required int sleepMinutes,
  }) {
    final minutesNow = now.hour * 60 + now.minute;
    var end = sleepMinutes - 60;
    if (end <= wakeMinutes) end += 24 * 60;
    if (minutesNow <= wakeMinutes) return 0;
    if (minutesNow >= end) return goal;
    return (goal * (minutesNow - wakeMinutes) / (end - wakeMinutes)).round();
  }
}
