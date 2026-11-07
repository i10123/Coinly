import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

// Saturday.
final _now = DateTime(2026, 11, 7, 18);

final _accounts = [
  BudgetAccount(
      'Основная карта', 'Карта', 100, Icons.credit_card_rounded, Colors.amber),
  BudgetAccount('Наличные', 'Кошелёк', 50, Icons.account_balance_wallet_rounded,
      Colors.green),
  BudgetAccount(
      'Карта 4821', 'Карта', 10, Icons.credit_card_rounded, Colors.blue),
];

final _categories = [
  FinanceCategory('Продукты', Icons.shopping_basket_rounded, Colors.green),
  FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.purple),
  FinanceCategory('Транспорт', Icons.directions_car_rounded, Colors.blue),
];

MoneyTransaction _past(String comment, String category) => MoneyTransaction(
      comment,
      '',
      -5,
      Icons.sell_rounded,
      Colors.grey,
      account: 'Наличные',
      date: DateTime(2026, 10, 1),
      category: category,
    );

final _history = [
  _past('Кофе', 'Кафе'),
  _past('кофе с собой', 'Кафе'),
  _past('Капучино', 'Кафе'),
  _past('Такси домой', 'Транспорт'),
  _past('такси', 'Транспорт'),
  _past('Лидл', 'Продукты'),
];

ParsedPhrase _parse(String text) => parsePhrase(text,
    now: _now, accounts: _accounts, categories: _categories, history: _history);

void main() {
  group('amounts', () {
    test('comma and dot decimals', () {
      expect(_parse('кофе 4,5').amount, 4.5);
      expect(_parse('кофе 4.5').amount, 4.5);
      expect(_parse('кофе 4.50').amount, 4.5);
    });

    test('thousands and k suffix', () {
      expect(_parse('ноутбук 1 200').amount, 1200);
      expect(_parse('ремонт 5к').amount, 5000);
      expect(_parse('ремонт 2,5k').amount, 2500);
    });

    test('several numbers: decimals win, otherwise the last one', () {
      expect(_parse('2 кофе 9').amount, 9);
      expect(_parse('2 кофе 9').comment, '2 кофе');
      expect(_parse('4 5').amount, 5, reason: '"4 5" must never become 4.5');
      expect(_parse('3 пирожка 7,40 1').amount, 7.4);
    });

    test('currency words and glued symbols are dropped', () {
      final parsed = _parse('кофе 4,5р');
      expect(parsed.amount, 4.5);
      expect(parsed.comment, 'кофе');
      expect(_parse(r'подписка 10 $').comment, 'подписка');
      expect(_parse('обед 12 руб').comment, 'обед');
    });
  });

  group('dates', () {
    test('relative words', () {
      expect(_parse('кофе 4 вчера').date, DateTime(2026, 11, 6));
      expect(_parse('кофе 4 позавчера').date, DateTime(2026, 11, 5));
      expect(_parse('кофе 4 сегодня').date, DateTime(2026, 11, 7));
    });

    test('weekdays point to the most recent one', () {
      expect(_parse('такси 8 в пятницу').date, DateTime(2026, 11, 6));
      expect(_parse('такси 8 в пятницу').comment, 'такси');
      expect(_parse('такси 8 пн').date, DateTime(2026, 11, 2));
      expect(_parse('такси 8 суббота').date, DateTime(2026, 11, 7));
    });

    test('dd.mm is a date only when another number is the amount', () {
      final both = _parse('такси 12.10 8,5');
      expect(both.date, DateTime(2026, 10, 12));
      expect(both.amount, 8.5);
      final alone = _parse('такси 12.10');
      expect(alone.date, isNull);
      expect(alone.amount, 12.10);
    });

    test('a date later in the year means last year', () {
      expect(_parse('подарок 28.12 40').date, DateTime(2025, 12, 28));
      expect(_parse('подарок 28.12.2026 40').date, DateTime(2026, 12, 28));
    });
  });

  group('accounts', () {
    test('full names, including names with digits', () {
      final parsed = _parse('бензин 40 карта 4821');
      expect(parsed.account, 'Карта 4821');
      expect(parsed.amount, 40);
      expect(parsed.comment, 'бензин');
    });

    test('a unique word prefix', () {
      expect(_parse('кофе 3 нал').account, 'Наличные');
      expect(_parse('кофе 3 основная').account, 'Основная карта');
      // "карт" fits two accounts, so nothing is guessed.
      expect(_parse('кофе 3 карт').account, isNull);
    });
  });

  group('categories learned on the device', () {
    test('from past comments', () {
      expect(_parse('кофе 4,5').category, 'Кафе');
      expect(_parse('такси 8').category, 'Транспорт');
    });

    test('from category names', () {
      expect(_parse('продукты 30').category, 'Продукты');
    });

    test('unknown words leave the category empty', () {
      expect(_parse('носки 12').category, isNull);
    });

    test('mixed signals are not guessed', () {
      expect(_parse('кофе такси 12').category, isNull);
    });

    test('a corrected entry is learned right away', () {
      final history = [..._history, _past('носки', 'Продукты')];
      final parsed = parsePhrase('носки 12',
          now: _now,
          accounts: _accounts,
          categories: _categories,
          history: [...history, _past('носки', 'Продукты')]);
      expect(parsed.category, 'Продукты');
    });
  });

  test('full phrase', () {
    final parsed = _parse('Капучино с собой 4,5 вчера нал');
    expect(parsed.amount, 4.5);
    expect(parsed.date, DateTime(2026, 11, 6));
    expect(parsed.account, 'Наличные');
    expect(parsed.category, 'Кафе');
    expect(parsed.comment, 'Капучино с собой');
  });

  group('review fixes', () {
    test('"2 кофе 4.5" is an amount, not the 4th of May', () {
      final parsed = _parse('2 кофе 4.5');
      expect(parsed.amount, 4.5);
      expect(parsed.date, isNull);
      expect(parsed.comment, '2 кофе');
    });

    test('numbers beyond the amount field limit are ignored', () {
      final parsed = _parse('посылка трек 80012345678901');
      expect(parsed.amount, isNull);
      expect(parsed.comment, 'посылка трек 80012345678901');
    });

    test('parts that were not applied stay in the comment', () {
      final parsed = _parse('такси 2 чел вчера нал');
      expect(parsed.amount, 2);
      expect(parsed.commentWithout(amount: false), 'такси 2 чел');
      expect(parsed.commentWithout(date: false), 'такси чел вчера');
      expect(parsed.commentWithout(account: false), 'такси чел нал');
      expect(parsed.commentWithout(amount: false, date: false, account: false),
          'такси 2 чел вчера нал');
    });

    test('currency and joined thousands follow the amount', () {
      final parsed = _parse('ноутбук 1 200 руб');
      expect(parsed.amount, 1200);
      expect(parsed.commentWithout(), 'ноутбук');
      expect(parsed.commentWithout(amount: false), 'ноутбук 1 200 руб');
    });

    test('account names keep their original spelling when not applied', () {
      final parsed = _parse('бензин 40 Карта 4821');
      expect(parsed.account, 'Карта 4821');
      expect(parsed.commentWithout(account: false), 'бензин Карта 4821');
    });
  });

  test('plain comments are left alone', () {
    final parsed = _parse('подарок маме');
    expect(parsed.recognizedAnything, isFalse);
    expect(parsed.comment, 'подарок маме');
  });

  group('expense form', () {
    Future<TransactionEditorResult?> enterPhrase(
        WidgetTester tester, String phrase,
        {String? typedAmount}) async {
      tester.view.physicalSize = const Size(1500, 3200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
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
                      initial: TransactionKind.expense,
                      accounts: _accounts,
                      categories: _categories,
                      history: _history,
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
      if (typedAmount != null) {
        await tester.enterText(find.byType(TextField).first, typedAmount);
      }
      final comment =
          find.widgetWithText(TextField, 'Комментарий (необязательно)');
      await tester.enterText(comment, phrase);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Сохранить операцию'));
      await tester.tap(find.text('Сохранить операцию'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('fills the form from a phrase and keeps only the words',
        (tester) async {
      final result = await enterPhrase(tester, 'кофе 4,5 вчера нал');
      final saved = result!.transaction!;

      expect(saved.amount, -4.5);
      expect(saved.category, 'Кафе');
      expect(saved.account, 'Наличные');
      expect(saved.title, 'кофе');
      expect(
          saved.date,
          DateTime(DateTime.now().year, DateTime.now().month,
              DateTime.now().day - 1));
    });

    testWidgets('never overwrites an amount typed by hand', (tester) async {
      final result = await enterPhrase(tester, 'кофе 4,5', typedAmount: '7');
      expect(result!.transaction!.amount, -7);
      expect(result.transaction!.category, 'Кафе');
    });
  });
}
