import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'settings_v1';

  static Future<SettingsStore> open() async => SettingsStore(await SharedPreferences.getInstance());

  AppSettings load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.decode(raw);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings s) => _prefs.setString(_key, s.encode());
}
