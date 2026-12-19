import 'package:home_widget/home_widget.dart';
import 'package:uuid/uuid.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../data/settings_store.dart';
import 'notification_service.dart';
import 'widget_service.dart';

/// Getränk eintragen, ohne dass die Oberfläche läuft
/// (aus Benachrichtigung oder Homescreen-Widget).
class QuickAdd {
  static Future<AppSettings> loadSettings() async => (await SettingsStore.open()).load();

  static Future<void> addDefaultCup({int? ml, bool fromWidget = false}) async {
    final settings = await loadSettings();
    final repo = await WaterRepository.open();
    final before = await repo.loadAll();
    await repo.upsertEntry(
      DrinkEntry(id: const Uuid().v4(), time: DateTime.now(), amountMl: ml ?? before.lastAmountMl),
    );
    final data = await repo.loadAll();
    await NotificationService.reschedule(settings, data);
    await WidgetService.update(settings, data, justAdded: fromWidget);
  }

  /// Warteschlange des Widgets (`ml@epochMs;…`) speichern. Feste IDs machen
  /// doppeltes Abarbeiten harmlos.
  static Future<int> insertPending(String batch) async {
    final items = parsePending(batch);
    if (items.isEmpty) return 0;
    final repo = await WaterRepository.open();
    for (final e in items) {
      await repo.upsertEntry(e);
    }
    return items.length;
  }

  static List<DrinkEntry> parsePending(String? batch) => [
    for (final part in (batch ?? '').split(';')) ?_parse(part),
  ];

  static DrinkEntry? _parse(String part) {
    final [ml, ms] = part.split('@').followedBy(['', '']).take(2).toList();
    final amount = int.tryParse(ml), millis = int.tryParse(ms);
    if (amount == null || amount <= 0 || millis == null) return null;
    return DrinkEntry(id: 'w-$millis-$amount', time: DateTime.fromMillisecondsSinceEpoch(millis), amountMl: amount);
  }

  /// Beim App-Start: Tipps nachholen, die das Widget nicht mehr speichern konnte.
  static Future<void> drainWidgetQueue() async {
    try {
      final batch = await HomeWidget.getWidgetData<String>(pendingKey);
      if (batch == null || batch.isEmpty) return;
      await insertPending(batch);
      final now = await HomeWidget.getWidgetData<String>(pendingKey) ?? '';
      final rest = now.startsWith(batch) ? now.substring(batch.length).replaceFirst(RegExp('^;'), '') : now;
      await HomeWidget.saveWidgetData<String>(pendingKey, rest);
    } catch (_) {
      // Widget-Daten nicht verfügbar – nichts nachzuholen.
    }
  }

  static const pendingKey = 'tl_pending';

  /// Erinnerungen neu planen und Widget mit dem echten Datenbankstand abgleichen.
  static Future<void> refresh() async {
    final settings = await loadSettings();
    final data = await (await WaterRepository.open()).loadAll();
    await NotificationService.reschedule(settings, data);
    await WidgetService.update(settings, data);
  }
}
