import 'package:flutter_test/flutter_test.dart';
import 'package:triliquid/core/format.dart';
import 'package:triliquid/data/models.dart';
import 'package:triliquid/data/water_data.dart';
import 'package:triliquid/logic/achievements.dart';
import 'package:triliquid/logic/goal_calculator.dart';
import 'package:triliquid/logic/reminder_planner.dart';
import 'package:triliquid/logic/stats.dart';
import 'package:triliquid/services/backup_service.dart';
import 'package:triliquid/services/quick_add.dart';
import 'package:triliquid/services/update_service.dart';

DrinkEntry e(String id, DateTime t, int ml) => DrinkEntry(id: id, time: t, amountMl: ml);

void main() {
  group('Format', () {
    test('ml und Liter', () {
      expect(formatMl(250), '250 ml');
      expect(formatMl(1250), '1,25 L');
      expect(formatMl(2000), '2 L');
      expect(formatMl(1500), '1,5 L');
      expect(dayKey(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });

  group('GoalCalculator', () {
    test('70 kg, mittel, gemäßigt', () {
      // 70 * 35 * 0.8 = 1960 + 350 = 2310 → 2300
      expect(GoalCalculator.recommend(weightKg: 70, activity: ActivityLevel.moderate, climate: Climate.temperate), 2300);
    });
    test('wird begrenzt', () {
      expect(GoalCalculator.recommend(weightKg: 35, activity: ActivityLevel.low, climate: Climate.temperate), 1500);
      expect(GoalCalculator.recommend(weightKg: 160, activity: ActivityLevel.high, climate: Climate.hot), 4500);
    });
  });

  group('Stats', () {
    final today = DateTime(2026, 11, 18);
    WaterData build(List<int> lastDaysTotals) {
      final entries = <DrinkEntry>[];
      for (var i = 0; i < lastDaysTotals.length; i++) {
        final d = addDays(today, -(lastDaysTotals.length - 1 - i));
        if (lastDaysTotals[i] > 0) entries.add(e('$i', d.add(const Duration(hours: 10)), lastDaysTotals[i]));
      }
      return WaterData(entries: entries, goalHistory: const [GoalChange('2026-01-01', 2000)], boosts: const {});
    }

    test('Serie zählt heute nur bei erreichtem Ziel, bricht sie aber nicht', () {
      final s = Stats(build([2000, 500, 2100, 2000, 2500, 300]), 2000, today);
      expect(s.streaks().current, 3);
      expect(s.streaks().longest, 3);
    });

    test('Zuschlag erhöht Tagesziel', () {
      final data = WaterData(
        entries: [e('a', today.add(const Duration(hours: 9)), 2100)],
        goalHistory: const [GoalChange('2026-01-01', 2000)],
        boosts: {
          dayKey(today): {BoostKind.sport: 500},
        },
      );
      final s = Stats(data, 2000, today).dayStat(today);
      expect(s.goal, 2500);
      expect(s.reached, isFalse);
    });

    test('Ziel-Historie gilt für vergangene Tage', () {
      final data = WaterData(
        entries: const [],
        goalHistory: const [GoalChange('2026-11-01', 2000), GoalChange('2026-11-10', 2600)],
        boosts: const {},
      );
      expect(data.baseGoalOn('2026-11-05', 9999), 2000);
      expect(data.baseGoalOn('2026-11-15', 9999), 2600);
      expect(data.baseGoalOn('2026-10-01', 9999), 2000);
    });

    test('expectedByNow', () {
      expect(
        Stats.expectedByNow(now: DateTime(2026, 1, 1, 7), goal: 2000, wakeMinutes: 7 * 60, sleepMinutes: 23 * 60),
        0,
      );
      expect(
        Stats.expectedByNow(now: DateTime(2026, 1, 1, 14, 30), goal: 2000, wakeMinutes: 7 * 60, sleepMinutes: 23 * 60),
        1000,
      );
    });
  });

  group('ReminderPlanner', () {
    const settings = AppSettings(
      remindersEnabled: true,
      wakeMinutes: 7 * 60,
      sleepMinutes: 22 * 60,
      reminderIntervalMin: 90,
      smartReminders: false,
    );

    test('nur in Wachzeit und nach letztem Getränk', () {
      final now = DateTime(2026, 11, 18, 10, 0);
      final plan = ReminderPlanner.plan(
        now: now,
        settings: settings,
        todayTotal: 500,
        todayGoal: 2000,
        lastDrink: DateTime(2026, 11, 18, 9, 45),
        days: 1,
      );
      expect(plan.first.time, DateTime(2026, 11, 18, 11, 15));
      for (final r in plan) {
        expect(r.time.hour >= 7 && r.time.isBefore(DateTime(2026, 11, 18, 21, 16)), isTrue);
      }
      expect(plan.first.body, contains('1,5 L'));
    });

    test('keine Erinnerungen heute nach erreichtem Ziel', () {
      final plan = ReminderPlanner.plan(
        now: DateTime(2026, 11, 18, 12),
        settings: settings,
        todayTotal: 2000,
        todayGoal: 2000,
        days: 2,
      );
      expect(plan.every((r) => r.time.day == 19), isTrue);
      expect(plan.first.time, DateTime(2026, 11, 19, 7, 30));
    });

    test('smart: häufiger, wenn man hinterherhinkt', () {
      final now = DateTime(2026, 11, 18, 16);
      final smart = ReminderPlanner.plan(
        now: now,
        settings: settings.copyWith(smartReminders: true),
        todayTotal: 200,
        todayGoal: 2000,
        days: 1,
      );
      final normal = ReminderPlanner.plan(now: now, settings: settings, todayTotal: 200, todayGoal: 2000, days: 1);
      expect(smart.length, greaterThan(normal.length));
    });

    test('aus = keine Erinnerungen', () {
      expect(
        ReminderPlanner.plan(now: DateTime.now(), settings: const AppSettings(), todayTotal: 0, todayGoal: 2000),
        isEmpty,
      );
    });
  });

  group('Backup', () {
    test('Export und Import ergeben dieselben Daten', () {
      final data = WaterData(
        entries: [e('x1', DateTime(2026, 11, 1, 8), 250), e('x2', DateTime(2026, 11, 1, 12), 500)],
        goalHistory: const [GoalChange('2026-11-01', 2300)],
        boosts: {
          '2026-11-01': {BoostKind.heat: 500},
        },
      );
      const settings = AppSettings(name: 'Test', weightKg: 80, paletteId: 'lagoon');
      final json = BackupCodec.encode(data, settings);
      final back = BackupCodec.decode(json);
      expect(back.data.entries.length, 2);
      expect(back.data.entries.first.id, 'x1');
      expect(back.data.totalOn('2026-11-01'), 750);
      expect(back.data.goalOn('2026-11-01', 0), 2800);
      expect(back.settings?.name, 'Test');
      expect(back.settings?.paletteId, 'lagoon');
    });

    test('fremde Dateien werden abgelehnt', () {
      expect(() => BackupCodec.decode('{"foo": 1}'), throwsA(isA<BackupException>()));
      expect(() => BackupCodec.decode('kein json'), throwsA(isA<BackupException>()));
    });
  });

  group('Erfolge', () {
    test('erster Schluck und Ziel', () {
      final today = DateTime(2026, 11, 18);
      final data = WaterData(
        entries: [e('a', DateTime(2026, 11, 18, 7, 30), 2100)],
        goalHistory: const [GoalChange('2026-11-18', 2000)],
        boosts: const {},
      );
      final ctx = AchievementContext(data, 2000, today);
      final unlocked = Achievement.all.where((a) => a.unlocked(ctx)).map((a) => a.id).toSet();
      expect(unlocked, containsAll(['first_drop', 'first_goal']));
      expect(unlocked.contains('streak_3'), isFalse);
    });
  });

  group('v0.2.1', () {
    test('Versionsvergleich für Updates', () {
      expect(UpdateService.isNewer('v0.2.2', '0.2.1'), isTrue);
      expect(UpdateService.isNewer('0.10.0', '0.9.9'), isTrue);
      expect(UpdateService.isNewer('v0.2.1', '0.2.1'), isFalse);
      expect(UpdateService.isNewer('0.2.0+9', '0.2.1'), isFalse);
      expect(UpdateService.normalize('V1.0.0+4'), '1.0.0');
    });

    test('Alte Gefäße ohne Stern: die ersten 4 landen im Widget', () {
      final raw = AppSettings().toJson()
        ..['cups'] = [
          for (var i = 0; i < 6; i++) {'id': 'c$i', 'name': 'G$i', 'ml': 100 + i * 50, 'icon': 'glass'},
        ];
      final s = AppSettings.fromJson(raw);
      expect(s.cups.where((c) => c.starred).length, 4);
      expect(Cup.forWidget(s.cups).map((c) => c.id), ['c0', 'c1', 'c2', 'c3']);
      final round = AppSettings.fromJson(s.copyWith(cups: [for (final c in s.cups) c.copyWith(starred: c.id == 'c5')]).toJson());
      expect(Cup.forWidget(round.cups).map((c) => c.id), ['c5']);
    });

    test('Widget-Warteschlange wird robust gelesen', () {
      final items = QuickAdd.parsePending('330@1765650000000;kaputt;;250@1765650001000;0@1');
      expect(items.map((e) => e.amountMl), [330, 250]);
      expect(items.first.id, 'w-1765650000000-330');
      expect(QuickAdd.parsePending(null), isEmpty);
    });
  });
}
