import 'dart:convert';

import 'package:flutter/material.dart';

/// Eine Getränkeart. Aktuell gibt es nur Wasser – weitere Arten lassen sich
/// einfach in [DrinkType.all] ergänzen. Der [hydrationFactor] bestimmt, wie
/// stark ein Getränk zum Tagesziel zählt (z. B. Kaffee ≈ 0,8).
class DrinkType {
  const DrinkType({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.hydrationFactor = 1.0,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final double hydrationFactor;

  static const water = DrinkType(id: 'water', name: 'Wasser', icon: Icons.water_drop_rounded, color: Color(0xFF2F80FF));

  /// Registrierte Getränkearten. Unbekannte IDs (z. B. aus einem Backup einer
  /// neueren Version) fallen auf Wasser zurück.
  static const all = <DrinkType>[water];

  static DrinkType byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => water);
}

class DrinkEntry {
  const DrinkEntry({required this.id, required this.time, required this.amountMl, this.typeId = 'water'});

  final String id;
  final DateTime time;
  final int amountMl;
  final String typeId;

  DrinkType get type => DrinkType.byId(typeId);

  /// Menge, die zum Tagesziel zählt.
  int get effectiveMl => (amountMl * type.hydrationFactor).round();

  DrinkEntry copyWith({DateTime? time, int? amountMl, String? typeId}) =>
      DrinkEntry(id: id, time: time ?? this.time, amountMl: amountMl ?? this.amountMl, typeId: typeId ?? this.typeId);

  Map<String, Object?> toJson() => {'id': id, 'ts': time.millisecondsSinceEpoch, 'ml': amountMl, 'type': typeId};

  factory DrinkEntry.fromJson(Map<String, Object?> j) => DrinkEntry(
    id: j['id'] as String,
    time: DateTime.fromMillisecondsSinceEpoch((j['ts'] as num).toInt()),
    amountMl: (j['ml'] as num).toInt(),
    typeId: (j['type'] as String?) ?? 'water',
  );
}

/// Ab [day] (yyyy-MM-dd) gilt das Tagesziel [goalMl].
class GoalChange {
  const GoalChange(this.day, this.goalMl);
  final String day;
  final int goalMl;
}

enum BoostKind {
  sport('Sport', Icons.directions_run_rounded),
  heat('Hitze', Icons.wb_sunny_rounded);

  const BoostKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Ein Trinkgefäß für die Schnelleingabe.
class Cup {
  const Cup({required this.id, required this.name, required this.ml, required this.iconKey, this.starred = false});

  final String id;
  final String name;
  final int ml;
  final String iconKey;

  /// Mit Stern markierte Gefäße erscheinen im Homescreen-Widget.
  final bool starred;

  /// Wie viele Gefäße das Widget höchstens zeigt.
  static const maxStarred = 4;

  IconData get icon => cupIcons[iconKey] ?? Icons.local_drink_rounded;

  Cup copyWith({String? name, int? ml, String? iconKey, bool? starred}) => Cup(
    id: id,
    name: name ?? this.name,
    ml: ml ?? this.ml,
    iconKey: iconKey ?? this.iconKey,
    starred: starred ?? this.starred,
  );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'ml': ml, 'icon': iconKey, 'star': starred};

  /// [legacyStar]: Wert für ältere Daten ohne Stern-Feld.
  factory Cup.fromJson(Map<String, Object?> j, {bool legacyStar = false}) => Cup(
    id: j['id'] as String,
    name: j['name'] as String,
    ml: (j['ml'] as num).toInt(),
    iconKey: (j['icon'] as String?) ?? 'glass',
    starred: (j['star'] as bool?) ?? legacyStar,
  );

  /// Die Gefäße fürs Widget: alle mit Stern (max. [maxStarred]); ohne Sterne die ersten.
  static List<Cup> forWidget(List<Cup> cups) {
    final starred = cups.where((c) => c.starred).take(maxStarred).toList();
    return starred.isNotEmpty ? starred : cups.take(maxStarred).toList();
  }

  static const defaults = <Cup>[
    Cup(id: 'sip', name: 'Schluck', ml: 100, iconKey: 'drop', starred: true),
    Cup(id: 'glass', name: 'Glas', ml: 250, iconKey: 'glass', starred: true),
    Cup(id: 'mug', name: 'Becher', ml: 330, iconKey: 'mug', starred: true),
    Cup(id: 'bottle', name: 'Flasche', ml: 500, iconKey: 'bottle', starred: true),
  ];
}

const cupIcons = <String, IconData>{
  'drop': Icons.water_drop_rounded,
  'glass': Icons.local_drink_rounded,
  'mug': Icons.coffee_rounded,
  'bottle': Icons.liquor_rounded,
  'sport': Icons.sports_gymnastics_rounded,
  'bubble': Icons.bubble_chart_rounded,
  'wine': Icons.wine_bar_rounded,
  'jug': Icons.science_rounded,
};

enum ActivityLevel {
  low('Wenig', 'Überwiegend sitzend', 0),
  moderate('Mittel', 'Regelmäßig in Bewegung', 350),
  high('Viel', 'Sport / körperliche Arbeit', 700);

  const ActivityLevel(this.label, this.description, this.extraMl);
  final String label;
  final String description;
  final int extraMl;
}

enum Climate {
  temperate('Gemäßigt', 0),
  warm('Warm', 300),
  hot('Heiß', 600);

  const Climate(this.label, this.extraMl);
  final String label;
  final int extraMl;
}

class AppSettings {
  const AppSettings({
    this.onboardingDone = false,
    this.name = '',
    this.weightKg = 70,
    this.activity = ActivityLevel.moderate,
    this.climate = Climate.temperate,
    this.goalAuto = true,
    this.manualGoalMl = 2000,
    this.wakeMinutes = 7 * 60,
    this.sleepMinutes = 22 * 60 + 30,
    this.remindersEnabled = false,
    this.reminderIntervalMin = 90,
    this.smartReminders = true,
    this.stopWhenGoalReached = true,
    this.themeMode = ThemeMode.system,
    this.paletteId = 'ocean',
    this.cups = Cup.defaults,
    this.haptics = true,
    this.boostMl = 500,
    this.unlockedAchievements = const {},
  });

  final bool onboardingDone;
  final String name;
  final double weightKg;
  final ActivityLevel activity;
  final Climate climate;
  final bool goalAuto;
  final int manualGoalMl;
  final int wakeMinutes;
  final int sleepMinutes;
  final bool remindersEnabled;
  final int reminderIntervalMin;
  final bool smartReminders;
  final bool stopWhenGoalReached;
  final ThemeMode themeMode;
  final String paletteId;
  final List<Cup> cups;
  final bool haptics;
  final int boostMl;
  final Set<String> unlockedAchievements;

  /// Standard-Menge für Benachrichtigung und Widget.
  int get defaultCupMl {
    final glass = cups.where((c) => c.ml >= 200 && c.ml <= 300);
    if (glass.isNotEmpty) return glass.first.ml;
    return cups.isNotEmpty ? cups.first.ml : 250;
  }

  AppSettings copyWith({
    bool? onboardingDone,
    String? name,
    double? weightKg,
    ActivityLevel? activity,
    Climate? climate,
    bool? goalAuto,
    int? manualGoalMl,
    int? wakeMinutes,
    int? sleepMinutes,
    bool? remindersEnabled,
    int? reminderIntervalMin,
    bool? smartReminders,
    bool? stopWhenGoalReached,
    ThemeMode? themeMode,
    String? paletteId,
    List<Cup>? cups,
    bool? haptics,
    int? boostMl,
    Set<String>? unlockedAchievements,
  }) => AppSettings(
    onboardingDone: onboardingDone ?? this.onboardingDone,
    name: name ?? this.name,
    weightKg: weightKg ?? this.weightKg,
    activity: activity ?? this.activity,
    climate: climate ?? this.climate,
    goalAuto: goalAuto ?? this.goalAuto,
    manualGoalMl: manualGoalMl ?? this.manualGoalMl,
    wakeMinutes: wakeMinutes ?? this.wakeMinutes,
    sleepMinutes: sleepMinutes ?? this.sleepMinutes,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    reminderIntervalMin: reminderIntervalMin ?? this.reminderIntervalMin,
    smartReminders: smartReminders ?? this.smartReminders,
    stopWhenGoalReached: stopWhenGoalReached ?? this.stopWhenGoalReached,
    themeMode: themeMode ?? this.themeMode,
    paletteId: paletteId ?? this.paletteId,
    cups: cups ?? this.cups,
    haptics: haptics ?? this.haptics,
    boostMl: boostMl ?? this.boostMl,
    unlockedAchievements: unlockedAchievements ?? this.unlockedAchievements,
  );

  Map<String, Object?> toJson() => {
    'onboardingDone': onboardingDone,
    'name': name,
    'weightKg': weightKg,
    'activity': activity.name,
    'climate': climate.name,
    'goalAuto': goalAuto,
    'manualGoalMl': manualGoalMl,
    'wakeMinutes': wakeMinutes,
    'sleepMinutes': sleepMinutes,
    'remindersEnabled': remindersEnabled,
    'reminderIntervalMin': reminderIntervalMin,
    'smartReminders': smartReminders,
    'stopWhenGoalReached': stopWhenGoalReached,
    'themeMode': themeMode.name,
    'paletteId': paletteId,
    'cups': cups.map((c) => c.toJson()).toList(),
    'haptics': haptics,
    'boostMl': boostMl,
    'unlockedAchievements': unlockedAchievements.toList(),
  };

  factory AppSettings.fromJson(Map<String, Object?> j) {
    const d = AppSettings();
    T pick<T>(String k, T fallback) {
      final v = j[k];
      return v is T ? v : fallback;
    }

    E pickEnum<E extends Enum>(String k, List<E> values, E fallback) {
      final v = j[k];
      return values.firstWhere((e) => e.name == v, orElse: () => fallback);
    }

    final cupsRaw = j['cups'];
    final cups = cupsRaw is List
        ? [
            // Bisher zeigte das Widget die ersten 4 – die bekommen bei alten Daten einen Stern.
            for (final (i, m) in cupsRaw.whereType<Map>().indexed)
              Cup.fromJson(m.cast<String, Object?>(), legacyStar: i < Cup.maxStarred),
          ]
        : d.cups;
    final unlockedRaw = j['unlockedAchievements'];

    return AppSettings(
      onboardingDone: pick('onboardingDone', d.onboardingDone),
      name: pick('name', d.name),
      weightKg: (j['weightKg'] as num?)?.toDouble() ?? d.weightKg,
      activity: pickEnum('activity', ActivityLevel.values, d.activity),
      climate: pickEnum('climate', Climate.values, d.climate),
      goalAuto: pick('goalAuto', d.goalAuto),
      manualGoalMl: (j['manualGoalMl'] as num?)?.toInt() ?? d.manualGoalMl,
      wakeMinutes: (j['wakeMinutes'] as num?)?.toInt() ?? d.wakeMinutes,
      sleepMinutes: (j['sleepMinutes'] as num?)?.toInt() ?? d.sleepMinutes,
      remindersEnabled: pick('remindersEnabled', d.remindersEnabled),
      reminderIntervalMin: (j['reminderIntervalMin'] as num?)?.toInt() ?? d.reminderIntervalMin,
      smartReminders: pick('smartReminders', d.smartReminders),
      stopWhenGoalReached: pick('stopWhenGoalReached', d.stopWhenGoalReached),
      themeMode: pickEnum('themeMode', ThemeMode.values, d.themeMode),
      paletteId: pick('paletteId', d.paletteId),
      cups: cups.isEmpty ? d.cups : cups,
      haptics: pick('haptics', d.haptics),
      boostMl: (j['boostMl'] as num?)?.toInt() ?? d.boostMl,
      unlockedAchievements: unlockedRaw is List ? unlockedRaw.whereType<String>().toSet() : d.unlockedAchievements,
    );
  }

  String encode() => jsonEncode(toJson());
  static AppSettings decode(String s) => AppSettings.fromJson((jsonDecode(s) as Map).cast<String, Object?>());
}
