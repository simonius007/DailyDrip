import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/settings_store.dart';
import 'services/notification_service.dart';
import 'services/quick_add.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
  );

  await initializeDateFormatting('de_DE');
  final store = await SettingsStore.open();
  final repo = await WaterRepository.open();
  await QuickAdd.drainWidgetQueue();
  final data = await repo.loadAll();

  await NotificationService.init();

  runApp(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        settingsStoreProvider.overrideWithValue(store),
        initialDataProvider.overrideWithValue(data),
      ],
      child: const TriliquidApp(),
    ),
  );
}

/// Einstiegspunkt für Tipps im Homescreen-Widget. Läuft in einer Flutter-Engine,
/// die `WidgetAddReceiver` nativ startet und für schnelle Mehrfach-Tipps offen
/// hält: Jeder Tipp kommt als `add`, am Ende einmal `flush`.
@pragma('vm:entry-point')
Future<void> widgetAddEntrypoint(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('triliquid/widget_add');
  channel.setMethodCallHandler((call) async {
    try {
      switch (call.method) {
        case 'add':
          await QuickAdd.insertPending(call.arguments as String);
        case 'flush':
          // Erinnerungen neu planen + Widget mit der Datenbank abgleichen
          await QuickAdd.refresh();
      }
    } catch (e) {
      debugPrint('Widget-Eintrag fehlgeschlagen: $e');
    }
    return null;
  });
  await channel.invokeMethod('ready');
}
