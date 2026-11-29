import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/water_data.dart';
import 'stats.dart';

class AchievementContext {
  AchievementContext(this.data, this.currentGoal, this.today) : stats = Stats(data, currentGoal, today) {
    _compute();
  }

  final WaterData data;
  final int currentGoal;
  final DateTime today;
  final Stats stats;

  late final int totalMl;
  late final int longestStreak;
  late final int reachedDays;
  late final int earlyBirdDays;
  late final double bestRatio;
  late final int maxDistinctHours;
  late final bool perfectWeek;
  late final int activeDays;

  void _compute() {
    totalMl = data.totalAllTime;
    longestStreak = stats.streaks().longest;
    var reached = 0, early = 0, distinct = 0;
    var ratio = 0.0;
    for (final key in data.daysWithEntries) {
      final list = data.entriesOn(key);
      final s = stats.dayStat(dayFromKey(key));
      if (s.reached) reached++;
      ratio = math.max(ratio, s.progress);
      if (list.any((e) => e.time.hour < 8)) early++;
      distinct = math.max(distinct, list.map((e) => e.time.hour).toSet().length);
    }
    reachedDays = reached;
    earlyBirdDays = early;
    bestRatio = ratio;
    maxDistinctHours = distinct;
    activeDays = data.daysWithEntries.length;

    var perfect = false;
    final first = data.firstDay;
    if (first != null) {
      var monday = startOfWeek(first);
      while (!perfect && !addDays(monday, 6).isAfter(startOfDay(today))) {
        perfect = stats.range(monday, addDays(monday, 6)).every((d) => d.reached);
        monday = DateTime(monday.year, monday.month, monday.day + 7);
      }
    }
    perfectWeek = perfect;
  }
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.progress,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  /// Liefert (aktuell, Ziel).
  final (num, num) Function(AchievementContext c) progress;

  bool unlocked(AchievementContext c) {
    final (cur, target) = progress(c);
    return cur >= target;
  }

  static List<Achievement> all = [
    Achievement(
      id: 'first_drop',
      title: 'Erster Schluck',
      description: 'Trage dein erstes Getränk ein.',
      icon: Icons.water_drop_rounded,
      color: const Color(0xFF3BA7FF),
      progress: (c) => (math.min(c.data.entries.length, 1), 1),
    ),
    Achievement(
      id: 'first_goal',
      title: 'Ziel erreicht',
      description: 'Erreiche zum ersten Mal dein Tagesziel.',
      icon: Icons.flag_rounded,
      color: const Color(0xFF22C3A6),
      progress: (c) => (math.min(c.reachedDays, 1), 1),
    ),
    Achievement(
      id: 'streak_3',
      title: 'Im Fluss',
      description: '3 Tage in Folge dein Ziel erreichen.',
      icon: Icons.local_fire_department_rounded,
      color: const Color(0xFFFF8A3D),
      progress: (c) => (math.min(c.longestStreak, 3), 3),
    ),
    Achievement(
      id: 'streak_7',
      title: 'Wochenwelle',
      description: '7 Tage in Folge dein Ziel erreichen.',
      icon: Icons.local_fire_department_rounded,
      color: const Color(0xFFFF6B3D),
      progress: (c) => (math.min(c.longestStreak, 7), 7),
    ),
    Achievement(
      id: 'streak_30',
      title: 'Monatsstrom',
      description: '30 Tage in Folge dein Ziel erreichen.',
      icon: Icons.whatshot_rounded,
      color: const Color(0xFFFF4D4D),
      progress: (c) => (math.min(c.longestStreak, 30), 30),
    ),
    Achievement(
      id: 'streak_100',
      title: 'Unaufhaltsam',
      description: '100 Tage in Folge dein Ziel erreichen.',
      icon: Icons.auto_awesome_rounded,
      color: const Color(0xFFB45CFF),
      progress: (c) => (math.min(c.longestStreak, 100), 100),
    ),
    Achievement(
      id: 'total_10',
      title: 'Eimer voll',
      description: 'Insgesamt 10 Liter getrunken.',
      icon: Icons.opacity_rounded,
      color: const Color(0xFF4F8BFF),
      progress: (c) => (math.min(c.totalMl / 1000, 10), 10),
    ),
    Achievement(
      id: 'total_100',
      title: 'Badewanne',
      description: 'Insgesamt 100 Liter getrunken.',
      icon: Icons.bathtub_rounded,
      color: const Color(0xFF3567FF),
      progress: (c) => (math.min(c.totalMl / 1000, 100), 100),
    ),
    Achievement(
      id: 'total_500',
      title: 'Aquarium',
      description: 'Insgesamt 500 Liter getrunken.',
      icon: Icons.set_meal_rounded,
      color: const Color(0xFF1F4FE0),
      progress: (c) => (math.min(c.totalMl / 1000, 500), 500),
    ),
    Achievement(
      id: 'total_1000',
      title: 'Tausendsassa',
      description: 'Insgesamt 1.000 Liter – ein ganzer Kubikmeter!',
      icon: Icons.waves_rounded,
      color: const Color(0xFF0B2FA8),
      progress: (c) => (math.min(c.totalMl / 1000, 1000), 1000),
    ),
    Achievement(
      id: 'early_bird',
      title: 'Frühaufsteher',
      description: 'An 5 Tagen vor 8 Uhr getrunken.',
      icon: Icons.wb_twilight_rounded,
      color: const Color(0xFFFFB648),
      progress: (c) => (math.min(c.earlyBirdDays, 5), 5),
    ),
    Achievement(
      id: 'steady',
      title: 'Gleichmäßig',
      description: 'An einem Tag in 6 verschiedenen Stunden getrunken.',
      icon: Icons.timeline_rounded,
      color: const Color(0xFF14B8A6),
      progress: (c) => (math.min(c.maxDistinctHours, 6), 6),
    ),
    Achievement(
      id: 'over_achiever',
      title: 'Übererfüller',
      description: '150 % deines Tagesziels an einem Tag.',
      icon: Icons.rocket_launch_rounded,
      color: const Color(0xFFEC4899),
      progress: (c) => (math.min(c.bestRatio * 100, 150).round(), 150),
    ),
    Achievement(
      id: 'perfect_week',
      title: 'Perfekte Woche',
      description: 'Von Montag bis Sonntag jeden Tag dein Ziel erreicht.',
      icon: Icons.calendar_month_rounded,
      color: const Color(0xFF8B5CF6),
      progress: (c) => (c.perfectWeek ? 1 : 0, 1),
    ),
    Achievement(
      id: 'regular',
      title: 'Stammgast',
      description: 'An 50 verschiedenen Tagen getrackt.',
      icon: Icons.event_available_rounded,
      color: const Color(0xFF06B6D4),
      progress: (c) => (math.min(c.activeDays, 50), 50),
    ),
  ];
}
