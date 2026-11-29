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
}
