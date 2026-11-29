import 'dart:math' as math;

import '../core/format.dart';
import '../data/models.dart';
import 'stats.dart';

class PlannedReminder {
  const PlannedReminder(this.time, this.title, this.body);
  final DateTime time;
  final String title;
  final String body;
}

/// Plant Trinkerinnerungen für heute und die nächsten Tage.
///
/// * nur innerhalb der Wachzeit (Start frühestens 30 min nach dem Aufstehen,
///   letzte Erinnerung spätestens 45 min vor dem Schlafengehen)
/// * heute: erst [AppSettings.reminderIntervalMin] nach dem letzten Getränk
/// * smart: liegt man hinter dem Soll, wird öfter erinnert, liegt man vorne, seltener
/// * bei erreichtem Ziel (optional) keine weiteren Erinnerungen heute
class ReminderPlanner {
  static const maxPerDay = 14;

  static List<PlannedReminder> plan({
    required DateTime now,
    required AppSettings settings,
    required int todayTotal,
    required int todayGoal,
    DateTime? lastDrink,
    int days = 3,
  }) {
    if (!settings.remindersEnabled) return const [];
    final result = <PlannedReminder>[];
    final base = settings.reminderIntervalMin.clamp(20, 360);

    for (var offset = 0; offset < days; offset++) {
      final day = DateTime(now.year, now.month, now.day + offset);
      final wake = day.add(Duration(minutes: settings.wakeMinutes));
      var sleep = day.add(Duration(minutes: settings.sleepMinutes));
      if (!sleep.isAfter(wake)) sleep = sleep.add(const Duration(days: 1));
      final first = wake.add(const Duration(minutes: 30));
      final last = sleep.subtract(const Duration(minutes: 45));

      var interval = base;
      DateTime start;
      if (offset == 0) {
        if (settings.stopWhenGoalReached && todayGoal > 0 && todayTotal >= todayGoal) continue;
        if (settings.smartReminders && todayGoal > 0) {
          final expected = Stats.expectedByNow(
            now: now,
            goal: todayGoal,
            wakeMinutes: settings.wakeMinutes,
            sleepMinutes: settings.sleepMinutes,
          );
          final diff = todayTotal - expected;
          if (diff < -0.15 * todayGoal) {
            interval = (base * 0.65).round();
          } else if (diff > 0.1 * todayGoal) {
            interval = (base * 1.4).round();
          }
          interval = interval.clamp(25, 360);
        }
        final anchor = (lastDrink != null && lastDrink.isAfter(wake)) ? lastDrink : now;
        start = anchor.add(Duration(minutes: interval));
        if (start.isBefore(first)) start = first;
        if (!start.isAfter(now)) start = now.add(Duration(minutes: interval));
      } else {
        start = first;
      }

      var t = start;
      var i = 0;
      while (!t.isAfter(last) && i < maxPerDay) {
        result.add(_message(t, offset == 0 ? math.max(0, todayGoal - todayTotal) : null, i));
        t = t.add(Duration(minutes: interval));
        i++;
      }
    }
    return result;
  }

  static const _titles = [
    'Zeit für einen Schluck 💧',
    'Kleine Trinkpause?',
    'Dein Körper sagt danke',
    'Wasser marsch!',
    'Bleib im Fluss 🌊',
    'Ein Glas geht immer',
  ];

  static PlannedReminder _message(DateTime t, int? remaining, int index) {
    final title = _titles[(t.day + index) % _titles.length];
    String body;
    if (remaining != null && remaining > 0) {
      body = 'Noch ${formatMl(remaining)} bis zu deinem Tagesziel.';
    } else if (t.hour < 10) {
      body = 'Starte mit einem Glas Wasser in den Tag.';
    } else if (t.hour >= 19) {
      body = 'Ein letztes Glas für heute – dann ist Feierabend.';
    } else {
      body = 'Regelmäßig kleine Mengen trinken hält dich konzentriert.';
    }
    return PlannedReminder(t, title, body);
  }
}
