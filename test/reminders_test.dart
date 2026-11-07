import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

MoneyTransaction _on(DateTime date) =>
    MoneyTransaction('Кофе', '', -5, Icons.local_cafe_rounded, Colors.brown,
        account: 'Карта', date: date, category: 'Кафе');

void main() {
  const evening = 20 * 60;

  test('plans the next seven evenings', () {
    final times = reminderTimes(
        now: DateTime(2026, 11, 7, 9),
        transactions: const [],
        minutes: evening);

    expect(times, hasLength(7));
    expect(times.first, DateTime(2026, 11, 7, 20));
    expect(times.last, DateTime(2026, 11, 13, 20));
  });

  test('skips today when an operation is already recorded', () {
    final times = reminderTimes(
      now: DateTime(2026, 11, 7, 9),
      transactions: [_on(DateTime(2026, 11, 7, 8, 30))],
      minutes: evening,
    );

    expect(times.first, DateTime(2026, 11, 8, 20));
    expect(times, hasLength(6));
  });

  test('skips today after the reminder time has passed', () {
    final times = reminderTimes(
        now: DateTime(2026, 11, 7, 21),
        transactions: const [],
        minutes: evening);
    expect(times.first, DateTime(2026, 11, 8, 20));
  });

  test('a backdated operation does not silence today', () {
    final times = reminderTimes(
      now: DateTime(2026, 11, 7, 9),
      transactions: [_on(DateTime(2026, 11, 6))],
      minutes: evening,
    );
    expect(times.first, DateTime(2026, 11, 7, 20));
  });

  test('works across month ends and custom times', () {
    final times = reminderTimes(
        now: DateTime(2026, 11, 30, 23),
        transactions: const [],
        minutes: 21 * 60 + 30,
        days: 2);
    expect(times, [DateTime(2026, 12, 1, 21, 30)]);
  });

  test('time label is zero-padded', () {
    expect(reminderTimeLabel(20 * 60), '20:00');
    expect(reminderTimeLabel(9 * 60 + 5), '09:05');
  });

  test('rescheduling is a no-op off Android', () async {
    await DailyReminder.reschedule(
        enabled: true, minutes: evening, transactions: const []);
    expect(await DailyReminder.requestPermission(), isFalse);
  });
}
