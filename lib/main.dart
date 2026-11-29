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

/// Einstiegspunkt für Tipps im Homescreen-Widget. Wird nativ von
/// `WidgetAddReceiver` in einer kurzlebigen Flutter-Engine gestartet.
@pragma('vm:entry-point')
Future<void> widgetAddEntrypoint(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('triliquid/widget_add');
  try {
    final ml = int.tryParse(args.isEmpty ? '' : args.first);
    if (ml != null && ml > 0) await QuickAdd.addDefaultCup(ml: ml);
  } catch (e) {
    debugPrint('Widget-Eintrag fehlgeschlagen: $e');
  } finally {
    await channel.invokeMethod('done');
  }
}
