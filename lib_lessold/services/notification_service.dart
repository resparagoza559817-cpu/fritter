import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';
import '../utils/format.dart';

/// Subscription reminders (Android only for now).
///
/// For every active subscription we schedule three notifications at 9:00 AM:
/// the day before it is due, on the due date, and the day after (overdue).
/// Whenever anything changes we cancel everything and schedule again, so the
/// notifications always match the data.
class NotificationService {
  late final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported => !kIsWeb && Platform.isAndroid;

  Future<void> _init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    const android = AndroidInitializationSettings('ic_stat_fritter');
    await _plugin.initialize(const InitializationSettings(android: android));
    _ready = true;
  }

  /// Asks Android for the notification permission. Returns true if allowed.
  Future<bool> askPermission() async {
    if (!supported) return false;
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  Future<void> cancelAll() async {
    if (!supported) return;
    await _init();
    await _plugin.cancelAll();
  }

  /// Replaces all scheduled reminders with ones for [subs].
  Future<void> scheduleAll(List<Subscription> subs) async {
    if (!supported) return;
    await _init();
    await _plugin.cancelAll();

    for (final s in subs) {
      final id = s.id;
      if (id == null) continue;
      final d = s.nextDue;
      final amount = moneyIn(s.currency, s.amountCents);

      await _schedule(
        id * 10 + 1,
        DateTime(d.year, d.month, d.day - 1, 9),
        '${s.name} is due tomorrow',
        '$amount · open Fritter to mark it as paid.',
      );
      await _schedule(
        id * 10 + 2,
        DateTime(d.year, d.month, d.day, 9),
        '${s.name} is due today',
        '$amount · open Fritter to mark it as paid.',
      );
      await _schedule(
        id * 10 + 3,
        DateTime(d.year, d.month, d.day + 1, 9),
        '${s.name} is overdue',
        'You have not marked this as paid yet ($amount).',
      );
    }
  }

  Future<void> _schedule(
      int id, DateTime when, String title, String body) async {
    if (!when.isAfter(DateTime.now())) return;
    // zonedSchedule wants a TZDateTime. We give it the exact moment in UTC,
    // so the notification fires at 9:00 AM phone time wherever you are.
    final moment =
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, when.millisecondsSinceEpoch);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      moment,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'subscription_reminders',
          'Subscription reminders',
          channelDescription: 'Reminders for subscriptions that are about to be due',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
