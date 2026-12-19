import 'dart:convert';
import 'dart:typed_data';

import '../core/format.dart';
import '../data/models.dart';
import '../data/water_data.dart';

class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Backup {
  const Backup({required this.data, required this.settings, required this.exportedAt});
  final WaterData data;
  final AppSettings? settings;
  final DateTime? exportedAt;
}

/// Export/Import als JSON-Datei – dient als Backup und zum Umzug auf ein anderes Handy.
class BackupCodec {
  static const format = 1;
  static const appId = 'daily-drip';

  static String fileName(DateTime now) =>
      'daily-drip-backup-${dayKey(now)}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.json';

  static String encode(WaterData data, AppSettings settings, {DateTime? now}) {
    final map = {
      'app': appId,
      'format': format,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'entries': data.entries.map((e) => e.toJson()).toList(),
      'goals': data.goalHistory.map((g) => {'day': g.day, 'ml': g.goalMl}).toList(),
      'boosts': [
        for (final day in data.boosts.entries)
          for (final b in day.value.entries) {'day': day.key, 'kind': b.key.name, 'ml': b.value},
      ],
      'settings': settings.toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static Uint8List encodeBytes(WaterData data, AppSettings settings) =>
      Uint8List.fromList(utf8.encode(encode(data, settings)));

  static Backup decode(String raw) {
    Object? json;
    try {
      json = jsonDecode(raw);
    } catch (_) {
      throw BackupException('Die Datei ist kein gültiges Daily-Drip-Backup.');
    }
    if (json is! Map || json['app'] != appId) {
      throw BackupException('Die Datei ist kein Daily-Drip-Backup.');
    }
    final fmt = json['format'];
    if (fmt is! int || fmt > format) {
      throw BackupException('Dieses Backup stammt aus einer neueren App-Version. Bitte Daily Drip aktualisieren.');
    }
    try {
      final entries = (json['entries'] as List? ?? [])
          .whereType<Map>()
          .map((m) => DrinkEntry.fromJson(m.cast<String, Object?>()))
          .where((e) => e.amountMl > 0)
          .toList();
      final goals = (json['goals'] as List? ?? [])
          .whereType<Map>()
          .map((m) => GoalChange(m['day'] as String, (m['ml'] as num).toInt()))
          .toList();
      final boosts = <String, Map<BoostKind, int>>{};
      for (final m in (json['boosts'] as List? ?? []).whereType<Map>()) {
        final kind = BoostKind.values.where((k) => k.name == m['kind']).firstOrNull;
        if (kind == null) continue;
        (boosts[m['day'] as String] ??= {})[kind] = (m['ml'] as num).toInt();
      }
      final settingsRaw = json['settings'];
      return Backup(
        data: WaterData(entries: entries, goalHistory: goals, boosts: boosts),
        settings: settingsRaw is Map ? AppSettings.fromJson(settingsRaw.cast<String, Object?>()) : null,
        exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? ''),
      );
    } catch (e) {
      throw BackupException('Das Backup ist beschädigt und konnte nicht gelesen werden.');
    }
  }
}
