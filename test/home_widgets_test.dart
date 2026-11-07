import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 7);
  final categories = [
    FinanceCategory('Продукты', Icons.shopping_basket_rounded, Colors.green),
    FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.purple),
    FinanceCategory('Дом', Icons.home_rounded, Colors.amber),
    FinanceCategory('Здоровье', Icons.favorite_rounded, Colors.red),
  ];
  MoneyTransaction expense(String category, double amount, DateTime date) =>
      MoneyTransaction(category, '', -amount, Icons.sell_rounded, Colors.grey,
          account: 'Карта', date: date, category: category);
  final transactions = [
    expense('Продукты', 100, DateTime(2026, 11, 2)),
    expense('Кафе', 30, DateTime(2026, 11, 3)),
    expense('Дом', 60, DateTime(2026, 11, 4)),
    expense('Здоровье', 10, DateTime(2026, 11, 5)),
    expense('Продукты', 999, DateTime(2026, 10, 5)),
    MoneyTransaction('Доход', '', 1500, Icons.work_rounded, Colors.green,
        kind: TransactionKind.income, date: DateTime(2026, 11, 1)),
  ];

  test('snapshot shows month totals and the top three categories', () {
    final snapshot = homeWidgetSnapshot(
      transactions: transactions,
      categories: categories,
      balance: 1234.5,
      currency: 'USD',
      hideAmounts: false,
      now: now,
    );

    expect(snapshot['balance'], r'1 234,50 $');
    expect(snapshot['income'], r'+ 1 500,00 $');
    expect(snapshot['expense'], r'− 200,00 $');
    expect(snapshot['month'], 'ноябрь 2026');
    expect(snapshot['category_0_name'], 'Продукты');
    expect(snapshot['category_0_amount'], r'100,00 $');
    expect(snapshot['category_1_name'], 'Дом');
    expect(snapshot['category_2_name'], 'Кафе');
    expect(snapshot['category_2_color'], Colors.purple.toARGB32().toString());
    expect(snapshot.containsKey('category_3_name'), isFalse);
  });

  test('hidden mode never writes amounts', () {
    final snapshot = homeWidgetSnapshot(
      transactions: transactions,
      categories: categories,
      balance: 1234.5,
      currency: 'BYN',
      hideAmounts: true,
      now: now,
    );

    for (final key in ['balance', 'income', 'expense', 'category_0_amount']) {
      expect(snapshot[key], '•••', reason: key);
    }
    expect(snapshot.values.any((value) => value.contains('1 234')), isFalse);
    // Category names stay visible so the widget is still useful.
    expect(snapshot['category_0_name'], 'Продукты');
  });

  test('BYN uses its code: launchers cannot draw the NBRB glyph', () {
    final snapshot = homeWidgetSnapshot(
      transactions: const [],
      categories: categories,
      balance: 10,
      currency: 'BYN',
      hideAmounts: false,
      now: now,
    );
    expect(snapshot['balance'], '10,00 BYN');
    expect(snapshot['category_0_name'], '');
  });

  test('widget links open the matching operation form', () {
    expect(widgetActionFromUri(Uri.parse('coinly://add?kind=expense')),
        TransactionKind.expense);
    expect(widgetActionFromUri(Uri.parse('coinly://add?kind=income')),
        TransactionKind.income);
    expect(widgetActionFromUri(Uri.parse('coinly://add?kind=transfer')),
        TransactionKind.transfer);
    expect(widgetActionFromUri(Uri.parse('coinly://open')), isNull);
    expect(widgetActionFromUri(Uri.parse('https://add?kind=expense')), isNull);
    expect(widgetActionFromUri(null), isNull);
  });

  test('syncing widgets is a no-op off Android', () async {
    await syncHomeWidgets({'balance': '1'});
  });
}
