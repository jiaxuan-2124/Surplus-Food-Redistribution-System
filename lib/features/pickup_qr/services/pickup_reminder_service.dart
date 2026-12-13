import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../reservation/models/reservation.dart';

/// Local notification service to remind customers to collect their reserved food.
/// Schedules up to 2 reminders per reservation:
///  1. 30 minutes before `pickupStart` (Pickup Starting Soon)
///  2. 15 minutes before `pickupEnd` (Last Call for Pickup)
class PickupReminderService {
  PickupReminderService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _channelId = 'secondplate_pickup_reminders';
  static const _channelName = 'Pickup Reminders';
  static const _channelDesc =
      'Reminders to collect your reserved surplus food before the pickup window ends.';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// Initializes the notification plugin and timezones once at app startup.
  static Future<void> init() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      debugPrint('PickupReminderService init skipped: $e');
    }
  }

  /// Requests Android 13+ notification permission if needed.
  static Future<bool> requestPermission() async {
    await init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static int _baseId(String reservationId) =>
      (reservationId.hashCode & 0x3fffffff) * 2;

  /// Schedules up to 2 pickup reminders (30 min before start + 15 min before end)
  /// and returns the list of scheduled [DateTime]s.
  static Future<List<DateTime>> schedulePickupReminder(Reservation r) async {
    final now = DateTime.now();
    final minFuture = now.add(const Duration(minutes: 1));
    final start = r.pickupStart;
    final end = r.pickupEnd;

    DateTime? beforeStart;
    if (start != null) {
      final candidate = start.subtract(const Duration(minutes: 30));
      if (candidate.isAfter(minFuture)) {
        beforeStart = candidate;
      }
    }

    DateTime? beforeEnd;
    if (end != null) {
      final candidate = end.subtract(const Duration(minutes: 15));
      // Avoid firing two notifications back-to-back on very short windows
      final distinctFromFirst = beforeStart == null ||
          candidate.difference(beforeStart).inMinutes.abs() >= 10;
      if (candidate.isAfter(minFuture) && distinctFromFirst) {
        beforeEnd = candidate;
      }
    }

    if (beforeStart == null && beforeEnd == null) return const [];

    await requestPermission();
    final scheduled = <DateTime>[];
    final id = _baseId(r.reservationId);
    final food = r.foodName ?? 'your food';

    if (beforeStart != null) {
      try {
        await _plugin.zonedSchedule(
          id,
          'Pickup Starting Soon — SecondPlate',
          'Your pickup for ${r.portionsLabel} of $food (Pass ${r.passCode}) '
              'starts in 30 minutes (${r.pickupLabel}).',
          tz.TZDateTime.from(beforeStart, tz.local),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        scheduled.add(beforeStart);
      } catch (e) {
        debugPrint('Failed to schedule start reminder: $e');
      }
    }

    if (beforeEnd != null) {
      try {
        await _plugin.zonedSchedule(
          id + 1,
          'Last Call for Pickup — SecondPlate',
          'Only 15 minutes left to collect ${r.portionsLabel} of $food '
              '(Pass ${r.passCode}) before the pickup window closes!',
          tz.TZDateTime.from(beforeEnd, tz.local),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        scheduled.add(beforeEnd);
      } catch (e) {
        debugPrint('Failed to schedule last-call reminder: $e');
      }
    }

    return scheduled;
  }

  /// Cancels any scheduled reminders for a reservation (e.g., if cancelled).
  static Future<void> cancelReminders(String reservationId) async {
    try {
      final id = _baseId(reservationId);
      await _plugin.cancel(id);
      await _plugin.cancel(id + 1);
    } catch (_) {}
  }

  /// Fires a demo pickup reminder notification after [seconds] seconds (default 10s).
  static Future<void> scheduleTestReminder(
    Reservation r, {
    int seconds = 10,
  }) async {
    await requestPermission();
    Timer(Duration(seconds: seconds), () async {
      try {
        await _plugin.show(
          (r.reservationId.hashCode ^ 0x5555) & 0x7fffffff,
          'Pickup Reminder — SecondPlate',
          'Time to collect ${r.portionsLabel} of '
              '${r.foodName ?? 'your food'} (Pass ${r.passCode})! '
              'Pickup: ${r.pickupLabel}',
          _details,
        );
      } catch (e) {
        debugPrint('Test reminder notification error: $e');
      }
    });
  }
}
