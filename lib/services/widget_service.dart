import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../data/water_data.dart';
import '../logic/goal_calculator.dart';
import '../logic/stats.dart';
import '../theme/palettes.dart';
import 'quick_add.dart';

/// Liefert dem nativen Android-Widget alle Daten, die es zum Zeichnen braucht.
class WidgetService {
  static const androidProvider = 'dev.triliquid.triliquid.TriliquidWidgetProvider';

  static Future<void> update(AppSettings settings, WaterData data, {bool justAdded = false}) async {
    try {
      final now = DateTime.now();
      final today = dayKey(now);
      final currentGoal = GoalCalculator.forSettings(settings);
      final goal = data.goalOn(today, currentGoal);
      final last = data.lastEntryOn(today);

      // Tipps aus dem Widget, die noch nicht in der Datenbank sind, mitzählen –
      // sonst springt die Anzeige kurz zurück.
      final known = data.entriesOn(today).map((e) => e.id).toSet();
      final queued = QuickAdd.parsePending(await HomeWidget.getWidgetData<String>(QuickAdd.pendingKey))
          .where((e) => dayKey(e.time) == today && !known.contains(e.id))
          .fold(0, (s, e) => s + e.effectiveMl);
      final palette = Palette.byId(settings.paletteId);
      final streak = Stats(data, currentGoal, startOfDay(now)).streaks().current;
      final cups = Cup.forWidget(settings.cups).map((c) => '${c.ml}|${c.iconKey}').join(';');

      final values = <String, Object>{
        'tl_day': today,
        'tl_total': data.totalOn(today) + queued,
        'tl_goal': goal,
        'tl_cup': data.lastAmountMl,
        'tl_cup_icon': _iconFor(settings, data.lastAmountMl),
        'tl_cups': cups,
        'tl_streak': streak,
        'tl_last': last == null
            ? ''
            : '${formatMinutes(last.time.hour * 60 + last.time.minute)} Uhr · ${formatMl(last.amountMl)}',
        'tl_wake': settings.wakeMinutes,
        'tl_sleep': settings.sleepMinutes,
        'tl_theme': settings.themeMode.name,
        'tl_c_top_l': palette.waterLight.$1.toARGB32(),
        'tl_c_bottom_l': palette.waterLight.$2.toARGB32(),
        'tl_c_top_d': palette.waterDark.$1.toARGB32(),
        'tl_c_bottom_d': palette.waterDark.$2.toARGB32(),
        'tl_c_bg_l': palette.bgLight.toARGB32(),
        'tl_c_bg_d': palette.bgDark.toARGB32(),
        'tl_c_card_d': palette.cardDark.toARGB32(),
        'tl_c_primary_l': palette.primaryLight.toARGB32(),
        'tl_c_primary_d': palette.primaryDark.toARGB32(),
      };
      for (final e in values.entries) {
        final v = e.value;
        if (v is int) {
          await HomeWidget.saveWidgetData<int>(e.key, v);
        } else {
          await HomeWidget.saveWidgetData<String>(e.key, v as String);
        }
      }
      if (justAdded) await HomeWidget.saveWidgetData<int>('tl_added_at', now.millisecondsSinceEpoch);
      await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    } catch (e) {
      debugPrint('Widget-Update fehlgeschlagen: $e');
    }
  }

  static String _iconFor(AppSettings s, int ml) {
    for (final c in s.cups) {
      if (c.ml == ml) return c.iconKey;
    }
    return 'drop';
  }
}
