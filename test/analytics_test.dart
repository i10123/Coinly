import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

MoneyTransaction _expense(String category, double amount, DateTime date,
        {Color color = Colors.green, IconData icon = Icons.sell_rounded}) =>
    MoneyTransaction(
      category,
      'Карта · Сегодня',
      -amount,
      icon,
      color,
      account: 'Карта',
      date: date,
      category: category,
    );

void main() {
  group('analytics periods', () {
    final november = DateTime(2026, 11);

    test('month covers the whole month', () {
      expect(analyticsRange(AnalyticsPeriod.month, november),
          DateRange(DateTime(2026, 11), DateTime(2026, 12)));
    });

    test('quarter contains the selected month', () {
      expect(analyticsRange(AnalyticsPeriod.quarter, november),
          DateRange(DateTime(2026, 10), DateTime(2027, 1)));
      expect(analyticsRange(AnalyticsPeriod.quarter, DateTime(2026, 2)),
          DateRange(DateTime(2026, 1), DateTime(2026, 4)));
    });

    test('year is the calendar year', () {
      expect(analyticsRange(AnalyticsPeriod.year, november),
          DateRange(DateTime(2026), DateTime(2027)));
    });

    test('week ends today in the current month', () {
      final range = analyticsRange(
          AnalyticsPeriod.week, november, DateTime(2026, 11, 7, 15));
      expect(range, DateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 8)));
    });

    test('week of a past month is its last seven days', () {
      final range = analyticsRange(
          AnalyticsPeriod.week, DateTime(2026, 9), DateTime(2026, 11, 7));
      expect(range, DateRange(DateTime(2026, 9, 24), DateTime(2026, 10, 1)));
    });

    test('previous ranges have the same length', () {
      expect(
        previousAnalyticsRange(AnalyticsPeriod.month,
            DateRange(DateTime(2026, 1), DateTime(2026, 2))),
        DateRange(DateTime(2025, 12), DateTime(2026, 1)),
      );
      expect(
        previousAnalyticsRange(AnalyticsPeriod.quarter,
            DateRange(DateTime(2026, 10), DateTime(2027, 1))),
        DateRange(DateTime(2026, 7), DateTime(2026, 10)),
      );
      expect(
        previousAnalyticsRange(AnalyticsPeriod.week,
            DateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 8))),
        DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 1)),
      );
      expect(
        previousAnalyticsRange(
            AnalyticsPeriod.year, DateRange(DateTime(2026), DateTime(2027))),
        DateRange(DateTime(2025), DateTime(2026)),
      );
    });

    test('range end is exclusive', () {
      final range = DateRange(DateTime(2026, 11), DateTime(2026, 12));
      expect(range.contains(DateTime(2026, 11, 30, 23, 59)), isTrue);
      expect(range.contains(DateTime(2026, 12)), isFalse);
    });
  });

  group('category totals', () {
    test('groups by category, not by comment, largest first', () {
      final date = DateTime(2026, 11, 3);
      final totals = expenseCategoryTotals([
        _expense('Продукты', 10, date),
        _expense('Продукты', 15, date).copyWith(title: 'Лидл'),
        _expense('Кафе', 30, date),
        const MoneyTransaction(
            'Доход', '', 500, Icons.work_rounded, Colors.green,
            kind: TransactionKind.income),
      ]);

      expect(totals.map((item) => item.name), ['Кафе', 'Продукты']);
      expect(totals.last.amount, 25);
      expect(totals.last.count, 2);
    });

    test('takes colours from the category list', () {
      final totals = expenseCategoryTotals(
        [_expense('Кафе', 30, DateTime(2026, 11, 3), color: Colors.red)],
        [FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.blue)],
      );
      expect(totals.single.color, Colors.blue);
      expect(totals.single.icon, Icons.local_cafe_rounded);
    });

    test('category spending within a range', () {
      final transactions = [
        _expense('Кафе', 30, DateTime(2026, 11, 3)),
        _expense('Кафе', 20, DateTime(2026, 10, 3)),
        _expense('Дом', 99, DateTime(2026, 11, 4)),
      ];
      expect(
        categorySpent(transactions, 'Кафе',
            DateRange(DateTime(2026, 11), DateTime(2026, 12))),
        30,
      );
    });

    test('percent change', () {
      expect(percentChange(120, 100), closeTo(20, .001));
      expect(percentChange(50, 100), closeTo(-50, .001));
      expect(percentChange(50, 0), isNull);
    });

    test('savings deposits are not counted as expenses', () {
      final totals = expenseCategoryTotals([
        MoneyTransaction(
            'В цель: Отпуск', '', -50, Icons.savings_rounded, Colors.green,
            kind: TransactionKind.savings,
            goal: 'Отпуск',
            date: DateTime(2026, 11, 3)),
      ]);
      expect(totals, isEmpty);
    });
  });

  group('analytics page', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const names = [
      'Продукты',
      'Транспорт',
      'Кафе',
      'Дом',
      'Здоровье',
      'Игры',
    ];

    Future<void> pumpPage(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1500, 3000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final transactions = [
        for (var index = 0; index < names.length; index++)
          _expense(names[index], (index + 1) * 10.0, today),
        _expense('Игры', 5, DateTime(today.year, today.month - 1, 10)),
      ];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AnalyticsPage(
            transactions: transactions,
            balance: 1000,
            categories: [
              for (final name in names)
                FinanceCategory(name, Icons.sell_rounded, Colors.amber),
            ],
          ),
        ),
      ));
    }

    testWidgets('shows every category with its amount', (tester) async {
      await pumpPage(tester);

      for (final name in names) {
        // Once in the donut legend and once in the list with amounts.
        expect(find.text(name), findsNWidgets(2), reason: name);
      }
      expect(find.textContaining('1 операция'), findsWidgets);
    });

    testWidgets('opens category details from the list', (tester) async {
      await pumpPage(tester);

      final tile = find.widgetWithText(CategorySpendingTile, 'Игры');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(CategoryDetailsPage), findsOneWidget);
      expect(find.text('Потрачено'), findsOneWidget);
      expect(find.text('Средний чек'), findsOneWidget);
      // 60 this month against 5 last month.
      expect(
          find.text('На 1100% больше, чем за прошлый месяц'), findsOneWidget);
    });

    testWidgets('switching the period keeps the page working', (tester) async {
      await pumpPage(tester);

      for (final label in ['Неделя', 'Квартал', 'Год', 'Месяц']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text('Расходы по категориям'), findsOneWidget);
      }
    });
  });
}
