import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/format.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/water_data.dart';
import '../logic/goal_calculator.dart';
import '../logic/reminder_planner.dart';
import 'quick_add.dart';

const actionDrink = 'drink';
const actionSnooze = 'snooze';

/// Wird von Android in einem Hintergrund-Isolate aufgerufen, wenn in einer
/// Benachrichtigung „+250 ml" oder „Später" angetippt wird.
@pragma('vm:entry-point')
void notificationBackgroundHandler(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await NotificationService.handleAction(response.actionId);
}

class NotificationService {
  NotificationService._();

  static final plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Wird von der App gesetzt, damit Vordergrund-Aktionen die UI aktualisieren.
  static VoidCallback? onDataChangedInForeground;

  static const _channelId = 'reminders';
  static const _snoozeId = 900;
  static const _firstReminderId = 1000;

  static Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('Zeitzone nicht ermittelbar: $e');
    }
    await plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_drop')),
      onDidReceiveNotificationResponse: (r) async {
        if (r.actionId == actionDrink || r.actionId == actionSnooze) {
          await handleAction(r.actionId);
          onDataChangedInForeground?.call();
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationBackgroundHandler,
    );
    _initialized = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<bool> requestPermission() async {
    await init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  static Future<bool> areEnabled() async {
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  static NotificationDetails _details(int cupMl) => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Trinkerinnerungen',
      channelDescription: 'Erinnert dich regelmäßig ans Trinken.',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_drop',
      color: const Color(0xFF2F80FF),
      category: AndroidNotificationCategory.reminder,
      actions: [
        AndroidNotificationAction(actionDrink, '+${formatMl(cupMl)} getrunken'),
        const AndroidNotificationAction(actionSnooze, 'In 30 Min.'),
      ],
    ),
  );

  static Future<void> handleAction(String? actionId) async {
    if (actionId == actionDrink) {
      await QuickAdd.addDefaultCup();
    } else if (actionId == actionSnooze) {
      await init();
      await plugin.zonedSchedule(
        id: _snoozeId,
        scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(minutes: 30)),
        notificationDetails: _details((await (await WaterRepository.open()).loadAll()).lastAmountMl),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Jetzt aber: ein Glas Wasser 💧',
        body: 'Du wolltest in 30 Minuten erinnert werden.',
      );
    }
  }

  /// Plant alle Erinnerungen neu, z. B. nach jedem Getränk oder einer Einstellungsänderung.
  static Future<void> reschedule(AppSettings settings, WaterData data) async {
    try {
      await init();
      await plugin.cancelAll();
      if (!settings.remindersEnabled) return;
      final now = DateTime.now();
      final today = dayKey(now);
      final goal = data.goalOn(today, GoalCalculator.forSettings(settings));
      final planned = ReminderPlanner.plan(
        now: now,
        settings: settings,
        todayTotal: data.totalOn(today),
        todayGoal: goal,
        lastDrink: data.lastEntryOn(today)?.time,
      );
      final details = _details(data.lastAmountMl);
      for (var i = 0; i < planned.length; i++) {
        final r = planned[i];
        await plugin.zonedSchedule(
          id: _firstReminderId + i,
          scheduledDate: tz.TZDateTime.from(r.time, tz.local),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
        );
      }
    } catch (e, st) {
      debugPrint('Erinnerungen konnten nicht geplant werden: $e\n$st');
    }
  }

  static Future<void> showTest(int ml) async {
    await init();
    await plugin.show(
      id: 1,
      title: 'So sehen deine Erinnerungen aus 💧',
      body: 'Tippe auf „+${formatMl(ml)} getrunken", ohne die App zu öffnen.',
      notificationDetails: _details(ml),
    );
  }
}
