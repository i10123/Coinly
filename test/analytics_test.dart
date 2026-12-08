import 'dart:collection';

import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

coinly.MoneyTransaction transaction(
  coinly.TransactionKind kind,
  double amount,
  DateTime date, {
  String? account = 'A',
  String? fromAccount,
}) =>
    coinly.MoneyTransaction(
      kind.name,
      '',
      amount,
      Icons.payments_rounded,
      Colors.blue,
      kind: kind,
      date: date,
      account: account,
      fromAccount: fromAccount,
    );

class _TrackingTransactions extends ListBase<coinly.MoneyTransaction> {
  _TrackingTransactions(this.items);

  final List<coinly.MoneyTransaction> items;
  var reads = 0;

  @override
  int get length => items.length;

  @override
  set length(int value) => throw UnsupportedError('Read-only test data');

  @override
  coinly.MoneyTransaction operator [](int index) {
    reads++;
    return items[index];
  }

  @override
  void operator []=(int index, coinly.MoneyTransaction value) =>
      throw UnsupportedError('Read-only test data');
}

void main() {
  test('weekly ranges stay anchored at a month boundary', () {
    final today = DateTime(2026, 3, 2, 15);
    final current = coinly.analyticsRange(
      coinly.AnalyticsPeriod.week,
      DateTime(2026, 3),
      today,
    );
    expect(current.start, DateTime(2026, 2, 24));
    expect(current.end, DateTime(2026, 3, 3));
    expect(current.contains(current.start), isTrue);
    expect(current.contains(current.end), isFalse);

    final february = coinly.analyticsRange(
      coinly.AnalyticsPeriod.week,
      DateTime(2026, 2),
      today,
    );
    expect(february.start, DateTime(2026, 2, 22));
    expect(february.end, DateTime(2026, 3));

    final april = coinly.analyticsRange(
      coinly.AnalyticsPeriod.week,
      DateTime(2026, 4),
      today,
    );
    expect(april.start, DateTime(2026, 4, 24));
    expect(april.end, DateTime(2026, 5));
  });

  testWidgets(
      'balance rolls back later entries and uses the applied account deltas',
      (tester) async {
    final transactions = _TrackingTransactions([
      transaction(coinly.TransactionKind.income, 200, DateTime(2026, 3, 1, 10)),
      transaction(
          coinly.TransactionKind.expense, -70, DateTime(2026, 3, 1, 12)),
      transaction(coinly.TransactionKind.savings, -30, DateTime(2026, 3, 2)),
      transaction(coinly.TransactionKind.debt, -15, DateTime(2026, 3, 9)),
      transaction(coinly.TransactionKind.debt, 5, DateTime(2026, 3, 10)),
      transaction(coinly.TransactionKind.debt, 80, DateTime(2026, 3, 12),
          account: null),
      transaction(coinly.TransactionKind.transfer, 150, DateTime(2026, 3, 14),
          account: 'B', fromAccount: 'A'),
      transaction(coinly.TransactionKind.expense, -40, DateTime(2026, 3, 16),
          account: 'Removed'),
      transaction(coinly.TransactionKind.transfer, 10, DateTime(2026, 3, 20),
          account: 'Removed', fromAccount: 'A'),
      transaction(coinly.TransactionKind.income, 25, DateTime(2026, 4)),
    ]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.BalanceChart(
          transactions: transactions,
          balance: 1105,
          accountNames: const {'A', 'B'},
          range: coinly.DateRange(DateTime(2026, 3), DateTime(2026, 4)),
          today: DateTime(2026, 4, 20),
        ),
      ),
    ));

    String displayedAmount() =>
        tester.widget<coinly.MoneyText>(find.byType(coinly.MoneyText)).amount;
    expect(displayedAmount(), '1 080,00');

    final canvas = find.descendant(
      of: find.byType(coinly.BalanceChart),
      matching: find.byType(GestureDetector),
    );
    final rect = tester.getRect(canvas);
    final readsBeforeScrubbing = transactions.reads;
    Future<void> tapMarchDay(int day) async {
      final left = rect.left + 8;
      final x = left + day / 31 * (rect.width - 16);
      await tester.tapAt(Offset(x, rect.center.dy));
      await tester.pump();
    }

    await tapMarchDay(0);
    expect(displayedAmount(), '1 000,00');
    await tapMarchDay(1);
    expect(displayedAmount(), '1 130,00');
    await tapMarchDay(9);
    expect(displayedAmount(), '1 085,00');
    await tapMarchDay(10);
    expect(displayedAmount(), '1 090,00');
    await tapMarchDay(20);
    expect(displayedAmount(), '1 080,00');

    await tester.dragFrom(
      rect.centerRight - const Offset(10, 0),
      Offset(-rect.width + 20, 0),
    );
    await tester.pump();
    expect(displayedAmount(), '1 000,00');
    expect(transactions.reads, readsBeforeScrubbing);
  });

  testWidgets('the balance chart ends today and omits future periods',
      (tester) async {
    final today = DateTime(2026, 12, 8, 14);
    Future<void> showRange(coinly.DateRange range) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: coinly.BalanceChart(
                transactions: [
                  transaction(coinly.TransactionKind.expense, -25, today),
                  transaction(coinly.TransactionKind.income, 100,
                      DateTime(2026, 12, 10)),
                ],
                balance: 175,
                accountNames: const {'A'},
                range: range,
                today: today,
              ),
            ),
          ),
        );

    await showRange(coinly.DateRange(DateTime(2026, 12), DateTime(2027)));
    expect(
        tester.widget<coinly.MoneyText>(find.byType(coinly.MoneyText)).amount,
        '75,00');
    expect(find.text('8 дек.'), findsWidgets);
    expect(find.text('31 дек.'), findsNothing);

    await showRange(coinly.DateRange(DateTime(2027), DateTime(2027, 2)));
    expect(find.byType(coinly.MoneyText), findsNothing);
    expect(find.text('Период ещё не начался'), findsOneWidget);
  });

  testWidgets(
      'analytics metrics and monthly flows agree and exclude internal moves',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final month = DateTime(now.year, now.month);
    final transactions = [
      transaction(coinly.TransactionKind.income, 500, month),
      transaction(coinly.TransactionKind.expense, -40, month),
      transaction(coinly.TransactionKind.savings, -30, month),
      transaction(coinly.TransactionKind.debt, 100, month),
      transaction(coinly.TransactionKind.transfer, 50, month, fromAccount: 'B'),
      transaction(coinly.TransactionKind.expense, -900,
          DateTime(now.year, now.month - 1)),
      transaction(coinly.TransactionKind.income, 999,
          DateTime(now.year, now.month + 1)),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.AnalyticsPage(
          transactions: transactions,
          balance: 600,
          accountNames: const {'A', 'B'},
        ),
      ),
    ));

    final flow = tester.widget<coinly.MonthlyFlowChart>(
      find.byType(coinly.MonthlyFlowChart),
    );
    expect(flow.data.last.month, month);
    expect(flow.data.last.income, 500);
    expect(flow.data.last.expense, 40);
    expect(flow.data[4].expense, 900);

    final amounts = tester
        .widgetList<coinly.MoneyText>(find.byType(coinly.MoneyText))
        .map((widget) => widget.amount);
    expect(amounts.where((amount) => amount == '500,00'), hasLength(2));
    expect(amounts.where((amount) => amount == '40,00'), hasLength(4));
    expect(tester.takeException(), isNull);
  });
}
