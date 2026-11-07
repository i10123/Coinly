import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.now();

MoneyTransaction _expense(String title, double amount,
        {String category = 'Продукты',
        String account = 'Карта',
        DateTime? date}) =>
    MoneyTransaction(
      title,
      '$account · Сегодня',
      -amount,
      Icons.shopping_basket_rounded,
      Colors.green,
      account: account,
      date: date ?? _now,
      category: category,
    );

final _salary = MoneyTransaction(
  'Зарплата',
  'Карта · Сегодня',
  2000,
  Icons.work_rounded,
  Colors.green,
  kind: TransactionKind.income,
  account: 'Карта',
  date: _now,
);

final _transfer = MoneyTransaction(
  'Снять наличные',
  'Карта → Наличные',
  100,
  Icons.swap_horiz_rounded,
  Colors.amber,
  kind: TransactionKind.transfer,
  account: 'Наличные',
  fromAccount: 'Карта',
  date: _now,
);

void main() {
  group('TransactionFilter', () {
    test('empty filter matches everything and is inactive', () {
      const filter = TransactionFilter();
      expect(filter.isActive, isFalse);
      expect(filter.matches(_expense('Лидл', 10)), isTrue);
      expect(filter.matches(_salary), isTrue);
    });

    test('query matches title, category, account and amount', () {
      final lidl = _expense('Лидл', 78.4);
      expect(const TransactionFilter(query: 'лид').matches(lidl), isTrue);
      expect(const TransactionFilter(query: 'продук').matches(lidl), isTrue);
      expect(const TransactionFilter(query: 'карта').matches(lidl), isTrue);
      expect(const TransactionFilter(query: '78,4').matches(lidl), isTrue);
      expect(const TransactionFilter(query: '78.40').matches(lidl), isTrue);
      expect(const TransactionFilter(query: 'кафе').matches(lidl), isFalse);
    });

    test('category filter keeps only expenses of those categories', () {
      const filter = TransactionFilter(categories: {'Кафе'});
      expect(filter.matches(_expense('Кофе', 5, category: 'Кафе')), isTrue);
      expect(filter.matches(_expense('Лидл', 5)), isFalse);
      expect(filter.matches(_salary), isFalse);
    });

    test('account filter matches both sides of a transfer', () {
      const cash = TransactionFilter(accounts: {'Наличные'});
      expect(cash.matches(_transfer), isTrue);
      expect(cash.matches(_expense('Лидл', 5)), isFalse);
      const card = TransactionFilter(accounts: {'Карта'});
      expect(card.matches(_transfer), isTrue);
    });

    test('amount range is inclusive', () {
      const filter = TransactionFilter(minAmount: 10, maxAmount: 20);
      expect(filter.matches(_expense('a', 10)), isTrue);
      expect(filter.matches(_expense('b', 20)), isTrue);
      expect(filter.matches(_expense('c', 9.99)), isFalse);
      expect(filter.matches(_expense('d', 20.01)), isFalse);
    });

    test('counts extra filters for the badge', () {
      const filter = TransactionFilter(
        query: 'x',
        categories: {'Кафе'},
        minAmount: 1,
        allTime: true,
      );
      expect(filter.extraFilterCount, 3);
      expect(filter.copyWith(minAmount: () => null).extraFilterCount, 2);
    });
  });

  group('transactions page', () {
    final transactions = [
      _expense('Лидл', 12),
      _expense('Кофе', 5, category: 'Кафе'),
      _salary,
      _transfer,
      _expense('Старая покупка', 40,
          date: DateTime(_now.year - 1, _now.month, 1)),
    ];

    Future<void> pumpPage(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1500, 3000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TransactionsPage(
            transactions: transactions,
            onAdd: (_) {},
            onEdit: (_) {},
            categories: [
              FinanceCategory(
                  'Продукты', Icons.shopping_basket_rounded, Colors.green),
              FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.purple),
            ],
            accounts: [
              BudgetAccount('Карта', 'Карта', 100, Icons.credit_card_rounded,
                  Colors.amber),
              BudgetAccount('Наличные', 'Кошелёк', 50,
                  Icons.account_balance_wallet_rounded, Colors.green),
            ],
          ),
        ),
      ));
    }

    testWidgets('header keeps the title height for the guided tour',
        (tester) async {
      await pumpPage(tester);
      final header = find
          .ancestor(of: find.text('Операции'), matching: find.byType(Row))
          .first;
      expect(tester.getSize(header).height,
          tester.getSize(find.text('Операции')).height);
    });

    testWidgets('search narrows the history', (tester) async {
      await pumpPage(tester);
      expect(find.text('Лидл'), findsOneWidget);
      expect(find.text('Кофе'), findsOneWidget);

      await tester.tap(find.byTooltip('Поиск'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'кофе');
      await tester.pumpAndSettle();

      expect(find.text('Лидл'), findsNothing);
      expect(find.text('Кофе'), findsOneWidget);
      expect(find.textContaining('Итоги по фильтру'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'нет такого');
      await tester.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
    });

    testWidgets('transfers tab shows only transfers', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.text('Переводы'));
      await tester.pumpAndSettle();

      expect(find.text('Снять наличные'), findsOneWidget);
      expect(find.text('Лидл'), findsNothing);
    });

    testWidgets('filter sheet applies category and all-time period',
        (tester) async {
      await pumpPage(tester);
      expect(find.text('Старая покупка'), findsNothing);

      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Всё время'));
      await tester.tap(find.descendant(
          of: find.byType(TransactionFilterSheet),
          matching: find.text('Продукты')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Применить'));
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();

      expect(find.text('Старая покупка'), findsOneWidget);
      expect(find.text('Лидл'), findsOneWidget);
      expect(find.text('Кофе'), findsNothing);
      expect(find.text('За всё время'), findsOneWidget);

      await tester.tap(find.text('Сбросить фильтры'));
      await tester.pumpAndSettle();
      expect(find.text('Старая покупка'), findsNothing);
      expect(find.text('Кофе'), findsOneWidget);
    });
  });
}
