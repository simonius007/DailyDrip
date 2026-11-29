import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Schlüssel eines Kalendertags im Format `yyyy-MM-dd`.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dayFromKey(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Montag der Woche von [d].
DateTime startOfWeek(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

final _intFmt = NumberFormat.decimalPattern('de_DE');

/// 250 → "250 ml", 1250 → "1,25 L", 2000 → "2 L".
String formatMl(num ml, {bool compact = false}) {
  if (ml.abs() >= 1000) {
    final l = ml / 1000;
    final digits = (ml % 1000 == 0) ? 0 : ((ml % 100 == 0) ? 1 : 2);
    return '${l.toStringAsFixed(digits).replaceAll('.', ',')}${compact ? 'L' : ' L'}';
  }
  return '${_intFmt.format(ml.round())}${compact ? 'ml' : ' ml'}';
}

/// Liter mit einer Nachkommastelle, z. B. "12,4 L".
String formatLiters(num ml, {int digits = 1}) => '${(ml / 1000).toStringAsFixed(digits).replaceAll('.', ',')} L';

String formatInt(num n) => _intFmt.format(n.round());

String formatMinutes(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

TimeOfDay timeOfDayFromMinutes(int minutes) => TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);

String greetingFor(DateTime now) {
  final h = now.hour;
  if (h < 5) return 'Gute Nacht';
  if (h < 11) return 'Guten Morgen';
  if (h < 14) return 'Mahlzeit';
  if (h < 18) return 'Hallo';
  return 'Guten Abend';
}

const weekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const weekdayLong = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
const monthShort = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];
