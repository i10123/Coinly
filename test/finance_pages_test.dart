import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

coinly.MoneyTransaction _expense(String name, DateTime date) =>
    coinly.MoneyTransaction(
      name,
      '',
      -10,
      Icons.shopping_basket_rounded,
      Colors.green,
      kind: coinly.TransactionKind.expense,
      date: date,
      category: 'Продукты',
    );

void _noop() {}

Widget _dashboard(
  ScrollController controller, {
  List<coinly.MoneyTransaction> transactions = const [],
  List<coinly.SavingsGoal> goals = const [],
}) =>
    MaterialApp(
      home: Scaffold(
        body: coinly.DashboardPage(
          balance: 123.45,
          transactions: transactions,
          accounts: const [],
          goals: goals,
          quickExpenses: const [],
          categories: const [],
          onOpenDebts: (_) {},
          scrollController: controller,
          onAdd: (_) {},
          onAccountTap: (_) {},
          onAddQuickExpense: _noop,
          onRunQuickExpense: (_) {},
          onAddGoal: _noop,
          onEditGoal: (_) {},
          onShowAll: _noop,
          onShowAccounts: _noop,
          onSettings: _noop,
        ),
      ),
    );

void main() {
  testWidgets('Account cards keep long names and share one height',
      (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const longName = 'Мой накопительный счёт на поездку к морю';
    final accounts = [
      coinly.BudgetAccount('Карта', 'Карта', 22, Icons.wallet, Colors.blue),
      coinly.BudgetAccount(longName, 'Карта', 155, Icons.wallet, Colors.blue),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.AccountsPage(
          accounts: accounts,
          cards: const [],
          onAdd: _noop,
          onEdit: (_) {},
          onAddCard: _noop,
          onEditCard: (_) {},
          onDeleteCard: (_) {},
          onCopyCardNumber: (_) {},
        ),
      ),
    ));
    final cards = find.byType(coinly.AccountCard);
    expect(
        tester.getSize(cards.first).height, tester.getSize(cards.last).height);
    final paragraph = tester.renderObject<RenderParagraph>(find.text(longName));
    final lines = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: longName.length),
    );
    expect(lines.map((box) => box.top).toSet().length, greaterThan(2));
    expect(lines.last.bottom, lessThanOrEqualTo(paragraph.size.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Transaction amounts share the same right edge', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            coinly.TransactionTile(item: _expense('Кофе', now)),
            coinly.TransactionTile(
              item: _expense('Покупки', now).copyWith(amount: -19234.72),
            ),
          ],
        ),
      ),
    ));
    final amounts = find.byType(coinly.MoneyText);
    expect(tester.getTopRight(amounts.first).dx,
        closeTo(tester.getTopRight(amounts.last).dx, .5));
  });

  testWidgets('recent entries follow the transaction date after backdating',
      (tester) async {
    final backdated = _expense('Поздно внесённый расход', DateTime(2026, 6, 4));
    final recent = _expense('Последний расход', DateTime(2026, 9, 20, 15));
    final middle = _expense('Ранее', DateTime(2026, 8, 10));
    final sameDate = _expense('Вторая запись в тот же момент', recent.date!);
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_dashboard(
      controller,
      transactions: [backdated, recent, middle, sameDate],
    ));
    final tiles = tester.widgetList<coinly.TransactionTile>(
      find.byType(coinly.TransactionTile),
    );
    expect(tiles.map((tile) => tile.item), [recent, sameDate, middle]);
  });

  testWidgets('hidden balance stays hidden while browsing savings goals',
      (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_dashboard(
      controller,
      goals: [
        coinly.SavingsGoal('Цель А', 100, 25, Colors.green),
        coinly.SavingsGoal('Цель Б', 120, 35, Colors.orange),
        coinly.SavingsGoal('Цель В', 150, 45, Colors.blue),
      ],
    ));

    await tester.tap(find.byTooltip('Скрыть баланс'));
    await tester.pumpAndSettle();

    final carousel = find.byType(PageView);
    for (var index = 0; index < 3; index++) {
      await tester.drag(carousel, const Offset(-700, 0));
      await tester.pumpAndSettle();
    }
    for (var index = 0; index < 3; index++) {
      await tester.drag(carousel, const Offset(700, 0));
      await tester.pumpAndSettle();
    }
    expect(find.byTooltip('Показать баланс'), findsOneWidget);
    expect(find.byTooltip('Скрыть баланс'), findsNothing);
  });

  testWidgets('an older card with only its last digits can be renamed',
      (tester) async {
    final card = coinly.CardDetails('Моя карта', 'Банк', 'BYN', '1234', '');
    coinly.CardDetails? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context)
                  .push(MaterialPageRoute<coinly.CardDetails>(
                builder: (_) => Scaffold(
                  body: SingleChildScrollView(
                    child: coinly.CardDetailsFormSheet(card: card),
                  ),
                ),
              ));
            },
            child: const Text('Открыть редактор'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Открыть редактор'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Основная карта');
    final save = find.text('Сохранить');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(result?.title, 'Основная карта');
    expect(result?.number, '1234');
    expect(result?.hasFullNumber, isFalse);
  });

  test('widget category data belongs to its stated calendar month', () {
    final transactions = [
      _expense('В декабре', DateTime(2026, 12, 31, 23, 59)),
      _expense('В январе', DateTime(2027, 1, 1)),
    ];
    final snapshot = coinly.homeWidgetSnapshot(
      transactions: transactions,
      categories: const [],
      balance: 123.45,
      currency: 'BYN',
      hideAmounts: true,
      now: DateTime(2027, 1, 1, 12),
    );
    expect(snapshot['categories_period'], '202701');
    expect(snapshot['title_categories'], contains('2027'));
    expect(snapshot['category_0_name'], 'Продукты');
    expect(snapshot['category_0_amount'], '•••');
    expect(snapshot['balance'], '•••');
    expect(snapshot['stale_categories'], isNotEmpty);

    final visibleSnapshot = coinly.homeWidgetSnapshot(
      transactions: transactions,
      categories: const [],
      balance: 123.45,
      currency: 'BYN',
      hideAmounts: false,
      now: DateTime(2027, 1, 1, 12),
    );
    expect(visibleSnapshot['category_0_amount'], '10,00 BYN');
  });
}
