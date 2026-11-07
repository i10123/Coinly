import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

final _groceries =
    FinanceCategory('Продукты', Icons.shopping_basket_rounded, Colors.green);
final _cafe = FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.purple);

MoneyTransaction _expense(
  String title,
  double amount, {
  FinanceCategory? look,
  String? category,
  DateTime? date,
  String account = 'Карта',
}) =>
    MoneyTransaction(
      title,
      '$account · Сегодня',
      -amount,
      (look ?? _groceries).icon,
      (look ?? _groceries).color,
      account: account,
      date: date ?? DateTime(2026, 11, 5),
      category: category,
    );

void main() {
  group('transaction category', () {
    test('category is stored separately and survives JSON', () {
      final transaction = _expense('Лидл', 12, category: 'Продукты');
      final restored = MoneyTransaction.fromJson(transaction.toJson());

      expect(restored.title, 'Лидл');
      expect(restored.category, 'Продукты');
      expect(restored.categoryName, 'Продукты');
    });

    test('old records without a category fall back to the title', () {
      final transaction = _expense('Продукты', 12);
      expect(transaction.categoryName, 'Продукты');
    });

    test('income and transfers have no category', () {
      const income = MoneyTransaction(
          'Доход', '', 10, Icons.work_rounded, Colors.green,
          kind: TransactionKind.income);
      expect(income.categoryName, isNull);
    });

    test('migration restores the category of a commented expense', () {
      final migrated = resolveTransactionCategories(
        [
          _expense('Продукты', 10),
          _expense('Лидл', 20),
          _expense('Капучино', 5, look: _cafe),
        ],
        [_groceries, _cafe],
      );

      expect(migrated.map((item) => item.category),
          ['Продукты', 'Продукты', 'Кафе']);
      // The comment stays visible as the operation title.
      expect(migrated[1].title, 'Лидл');
    });

    test('migration leaves ambiguous records untouched', () {
      final first =
          FinanceCategory('Обучение', Icons.sell_rounded, Colors.amber);
      final second = FinanceCategory('Хобби', Icons.sell_rounded, Colors.amber);
      final migrated = resolveTransactionCategories(
        [_expense('Курс', 10, look: first)],
        [first, second],
      );

      expect(migrated.single.category, isNull);
      expect(migrated.single.categoryName, 'Курс');
    });

    test('AppData.fromJson migrates old backups', () {
      final json = AppData(
        transactions: [_expense('Лидл', 20)],
        balance: 0,
        accounts: [],
        categories: [_groceries, _cafe],
        goals: [],
        currency: 'BYN',
      ).toJson();
      (json['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .single
          .remove('category');

      final data = AppData.fromJson(json);
      expect(data.transactions.single.category, 'Продукты');
    });

    test('renaming a category updates operations', () {
      final renamed = renameCategoryInTransactions(
        [
          _expense('Продукты', 10, category: 'Продукты'),
          _expense('Лидл', 20, category: 'Продукты'),
          _expense('Капучино', 5, look: _cafe, category: 'Кафе'),
        ],
        'Продукты',
        'Еда',
      );

      expect(renamed.map((item) => item.categoryName), ['Еда', 'Еда', 'Кафе']);
      expect(renamed.map((item) => item.title), ['Еда', 'Лидл', 'Капучино']);
    });

    test('savings deposits are not expenses in the export model', () {
      final deposit = MoneyTransaction.fromJson({
        'title': 'В цель: Отпуск',
        'subtitle': '',
        'amount': -50,
        'kind': 'savings',
        'goal': 'Отпуск',
      });
      expect(deposit.kind, TransactionKind.savings);
      expect(deposit.goal, 'Отпуск');
      expect(deposit.categoryName, isNull);
    });
  });

  group('categories page', () {
    testWidgets('shows spending this month and opens details', (tester) async {
      tester.view.physicalSize = const Size(1500, 3000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final transactions = [
        _expense('Лидл', 12, category: 'Продукты', date: now),
        _expense('Продукты', 8, category: 'Продукты', date: now),
      ];
      String? renamedFrom;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CategoriesPage(
            categories: [_groceries, _cafe],
            transactions: transactions,
            onChanged: () {},
            onRenamed: (previous, _) => renamedFrom = previous,
          ),
        ),
      ));

      expect(find.textContaining('20,00'), findsWidgets);
      expect(find.textContaining('2 операции'), findsOneWidget);
      expect(find.text('В этом месяце трат нет'), findsOneWidget);

      await tester.tap(find.text('Продукты'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryDetailsPage), findsOneWidget);
      expect(find.text('Лидл'), findsOneWidget);
      expect(renamedFrom, isNull);
    });
  });

  group('transaction editor', () {
    Future<TransactionEditorResult?> openEditor(
        WidgetTester tester, MoneyTransaction transaction) async {
      TransactionEditorResult? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<TransactionEditorResult>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AddTransactionSheet(
                      dark: true,
                      initial: transaction.kind,
                      accounts: [
                        BudgetAccount('Карта', 'Карта', 100,
                            Icons.credit_card_rounded, Colors.amber),
                      ],
                      categories: [_groceries, _cafe],
                      transaction: transaction,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Сохранить операцию'));
      await tester.tap(find.text('Сохранить операцию'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('keeps the category and the comment of an expense',
        (tester) async {
      final result = await openEditor(
          tester, _expense('Капучино', 5, look: _cafe, category: 'Кафе'));

      final saved = result!.transaction!;
      expect(saved.category, 'Кафе');
      expect(saved.title, 'Капучино');
      expect(saved.icon, _cafe.icon);
    });

    testWidgets('keeps the comment of a transfer', (tester) async {
      final result = await openEditor(
        tester,
        MoneyTransaction(
          'В накопления',
          'Карта → Карта',
          25,
          Icons.swap_horiz_rounded,
          Colors.amber,
          kind: TransactionKind.transfer,
          account: 'Карта',
          fromAccount: 'Карта',
          date: DateTime(2026, 11, 5),
        ),
      );

      expect(result!.transaction!.title, 'В накопления');
    });
  });
}
