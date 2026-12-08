import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

coinly.MoneyTransaction _expense(
  String title,
  DateTime date, {
  String account = 'Карта A',
  String category = 'Продукты',
  double amount = -1234.50,
}) =>
    coinly.MoneyTransaction(
      title,
      '',
      amount,
      Icons.payments_rounded,
      Colors.blue,
      kind: coinly.TransactionKind.expense,
      date: date,
      account: account,
      category: category,
    );

void main() {
  test('search finds displayed and pasted amounts with separators and signs',
      () {
    final expense = _expense('Покупка', DateTime(2026, 12, 8));
    for (final query in [
      '234,50',
      '1234.50',
      '1 234,50',
      '−1\u202f234,50 BYN',
      '1,234.50',
      '1.234,50 €',
      '−1234,50\uE901',
    ]) {
      expect(coinly.TransactionFilter(query: query).matches(expense), isTrue,
          reason: query);
    }
    expect(const coinly.TransactionFilter(query: '+1,234.50').matches(expense),
        isFalse);
    expect(const coinly.TransactionFilter(query: '1,235.50').matches(expense),
        isFalse);
  });

  testWidgets('monthly history is ordered by local date after editing',
      (tester) async {
    final now = DateTime.now();
    final month = DateTime(now.year, now.month);
    final editedDay = DateTime(now.year, now.month, 7);
    final upcoming = DateTime(now.year, now.month + 1, 3);
    final transactions = [
      _expense('Ранняя запись', month),
      _expense('Первое совпадение', editedDay),
      _expense('Будущая запись', upcoming),
      _expense('Второе совпадение', editedDay),
      _expense('Граница месяца по UTC', month.toUtc()),
    ];

    Future<void> pumpHistory() => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: coinly.TransactionsPage(
              transactions: transactions,
              onEdit: (_) {},
            ),
          ),
        ));
    Iterable<String> visibleTitles() => tester
        .widgetList<coinly.TransactionTile>(find.byType(coinly.TransactionTile))
        .map((tile) => tile.item.title);

    await pumpHistory();
    expect(visibleTitles(), [
      'Первое совпадение',
      'Второе совпадение',
      'Ранняя запись',
      'Граница месяца по UTC',
    ]);

    transactions[0] =
        transactions[0].copyWith(date: DateTime(now.year, now.month, 12));
    await pumpHistory();
    expect(visibleTitles().first, 'Ранняя запись');

    await tester.tap(find.byTooltip('Следующий месяц'));
    await tester.pumpAndSettle();
    expect(visibleTitles(), ['Будущая запись']);
  });

  testWidgets('renaming a filtered account clears its stale filter',
      (tester) async {
    final now = DateTime.now();
    final accounts = [
      coinly.BudgetAccount('Карта A', 'Карта', 0,
          Icons.account_balance_wallet_rounded, Colors.blue),
      coinly.BudgetAccount('Карта B', 'Карта', 0,
          Icons.account_balance_wallet_rounded, Colors.blue),
    ];
    final transactions = [
      _expense('Первая покупка', now),
      _expense('Вторая покупка', now, account: 'Карта B'),
    ];
    Future<void> pumpHistory() => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: coinly.TransactionsPage(
              transactions: transactions,
              accounts: accounts,
              onEdit: (_) {},
            ),
          ),
        ));

    await pumpHistory();
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Карта A'));
    final apply = find.text('Применить');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.text('Первая покупка'), findsOneWidget);
    expect(find.text('Вторая покупка'), findsNothing);

    accounts[0].name = 'Новая карта';
    transactions[0] = transactions[0].copyWith(account: accounts[0].name);
    await pumpHistory();
    expect(find.text('Первая покупка'), findsOneWidget);
    expect(find.text('Вторая покупка'), findsOneWidget);
    expect(find.text('Сбросить фильтры'), findsNothing);
  });

  testWidgets(
      'category comparison and totals update when entries move or disappear',
      (tester) async {
    final transactions = [
      _expense('Перенос', DateTime(2026, 12, 2), amount: -6),
      _expense('Удаление', DateTime(2026, 12, 1), amount: -995),
      _expense('Прошлый месяц', DateTime(2026, 11, 1), amount: -1000),
    ];
    await tester.pumpWidget(MaterialApp(
      home: coinly.CategoryDetailsPage(
        name: 'Продукты',
        icon: Icons.shopping_basket_rounded,
        color: Colors.blue,
        transactions: transactions,
        period: coinly.AnalyticsPeriod.month,
        range: coinly.DateRange(DateTime(2026, 12), DateTime(2027)),
        onEditTransaction: (entry) async {
          if (entry.title == 'Перенос') {
            final index = transactions.indexOf(entry);
            transactions[index] = entry.copyWith(category: 'Кафе');
          } else {
            transactions.remove(entry);
          }
        },
      ),
    ));

    String total() => tester
        .widget<coinly.MoneyText>(find.byType(coinly.MoneyText).first)
        .amount;
    expect(total(), '1 001,00');
    expect(find.text('На <1% больше, чем за прошлый месяц'), findsOneWidget);

    await tester.ensureVisible(find.text('Перенос'));
    await tester.tap(find.text('Перенос'));
    await tester.pumpAndSettle();
    expect(total(), '995,00');
    expect(find.text('Перенос'), findsNothing);

    await tester.ensureVisible(find.text('Удаление'));
    await tester.tap(find.text('Удаление'));
    await tester.pumpAndSettle();
    expect(total(), '0,00');
    expect(find.text('Нет операций за этот период'), findsOneWidget);
  });

  testWidgets('analytics can select a seven-day range in the middle of a month',
      (tester) async {
    final now = DateTime.now();
    final dateInside = DateTime(now.year, now.month - 1, 15);
    final dateOutside = DateTime(now.year, now.month - 1, 19);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.AnalyticsPage(
          transactions: [
            _expense('Внутри недели', dateInside, amount: -40),
            _expense('Вне недели', dateOutside, amount: -90),
          ],
          balance: 100,
          accountNames: const {'Карта A'},
        ),
      ),
    ));
    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();

    final range = coinly.DateRange(
      DateTime(dateInside.year, dateInside.month, 9),
      DateTime(dateInside.year, dateInside.month, 16),
    );
    expect(
        find.text(
            coinly.analyticsPeriodTitle(coinly.AnalyticsPeriod.week, range)),
        findsOneWidget);
    expect(
      tester
          .widgetList<coinly.MoneyText>(find.byType(coinly.MoneyText))
          .elementAt(1)
          .amount,
      '40,00',
    );
  });
}
