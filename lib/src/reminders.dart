part of '../main.dart';

// Evening reminder: a notification on days without any recorded operation.
// One-shot notifications are planned a week ahead and re-planned on every
// save, so a day with operations never gets a reminder.

const _defaultReminderMinutes = 20 * 60;
const _reminderDaysAhead = 7;
const _reminderBaseId = 4100;

/// Moments for the next reminders: the chosen time of each of the next
/// [days] days, skipping past moments and days that already have operations.
List<DateTime> reminderTimes({
  required DateTime now,
  required Iterable<MoneyTransaction> transactions,
  required int minutes,
  int days = _reminderDaysAhead,
}) {
  final busyDays = {
    for (final transaction in transactions) _dayKey(_dateOf(transaction)),
  };
  final result = <DateTime>[];
  for (var offset = 0; offset < days; offset++) {
    final moment = DateTime(
        now.year, now.month, now.day + offset, minutes ~/ 60, minutes % 60);
    if (!moment.isAfter(now) || busyDays.contains(_dayKey(moment))) continue;
    result.add(moment);
  }
  return result;
}

int _dayKey(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

String reminderTimeLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

class DailyReminder {
  DailyReminder._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _ready;

  static bool get _supported {
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _initialize() => _ready ??= () async {
        try {
          final initialized = await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_notification'),
            ),
          );
          return initialized ?? false;
        } catch (_) {
          return false;
        }
      }();

  /// Asks for the notification permission (Android 13+). True when allowed.
  static Future<bool> requestPermission() async {
    if (!_supported || !await _initialize()) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _queue = Future.value();
  static var _generation = 0;

  /// Replaces all planned reminders. Calls run one after another and only the
  /// latest one is applied, so quick successive saves cannot interleave.
  static Future<void> reschedule({
    required bool enabled,
    required int minutes,
    required Iterable<MoneyTransaction> transactions,
  }) {
    final generation = ++_generation;
    final snapshot = List.of(transactions);
    return _queue = _queue.catchError((_) {}).then((_) {
      if (generation != _generation) return null;
      return _reschedule(
          enabled: enabled, minutes: minutes, transactions: snapshot);
    });
  }

  static Future<void> _reschedule({
    required bool enabled,
    required int minutes,
    required List<MoneyTransaction> transactions,
  }) async {
    if (!_supported || !await _initialize()) return;
    try {
      for (var index = 0; index < _reminderDaysAhead; index++) {
        await _plugin.cancel(id: _reminderBaseId + index);
      }
      if (!enabled) return;
      final english = _appLanguage == AppLanguage.english;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'coinly_daily_reminder',
          english ? 'Reminders' : 'Напоминания',
          channelDescription: english
              ? 'Evening reminder to record the day’s spending'
              : 'Вечернее напоминание записать траты за день',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          color: _amber,
        ),
      );
      final times = reminderTimes(
          now: DateTime.now(), transactions: transactions, minutes: minutes);
      for (var index = 0; index < times.length; index++) {
        await _plugin.zonedSchedule(
          id: _reminderBaseId + index,
          // A fixed instant: the plan is refreshed far more often than
          // time-zone or daylight-saving changes happen.
          scheduledDate: tz.TZDateTime.from(times[index], tz.UTC),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Coinly',
          body: english
              ? 'No transactions today yet. Record what you spent?'
              : 'Сегодня ещё нет операций. Запишем траты за день?',
        );
      }
    } catch (_) {
      // A reminder must never break saving the budget.
    }
  }
}
