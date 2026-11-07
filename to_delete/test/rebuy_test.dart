import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 11, 20, 12);

MoneyTransaction _expense(double amount, int daysAgo,
        {String category = 'Кафе', RebuyAnswer? rebuy, String? title}) =>
    MoneyTransaction(
      title ?? category,
      '',
      -amount,
      Icons.local_cafe_rounded,
      Colors.purple,
      account: 'Карта',
      date: DateTime(_now.year, _now.month, _now.day - daysAgo, 10),
      category: category,
      rebuy: rebuy,
    );

void main() {
  group('candidates', () {
    final history = [
      _expense(5, 40),
      _expense(6, 35),
      _expense(7, 30),
      _expense(8, 25),
      _expense(30, 5, title: 'Ужин'), // large and recent
      _expense(6, 4), // small
      _expense(40, 1), // too fresh
      _expense(45, 20), // too old
    ];

    test('asks about recent unusually large purchases only', () {
      final candidates = rebuyCandidates(transactions: history, now: _now);
      expect(candidates.map((item) => item.title), ['Ужин']);
    });

    test('skips rated, muted and other kinds', () {
      final rated = [
        ...history.where((item) => item.title != 'Ужин'),
        _expense(30, 5, title: 'Ужин', rebuy: RebuyAnswer.yes),
      ];
      expect(rebuyCandidates(transactions: rated, now: _now), isEmpty);
      expect(
          rebuyCandidates(
              transactions: history, now: _now, mutedCategories: {'Кафе'}),
          isEmpty);
      final savings = MoneyTransaction(
          'В цель', '', -500, Icons.savings_rounded, Colors.green,
          kind: TransactionKind.savings,
          date: DateTime(2026, 11, 15),
          goal: 'Отпуск');
      expect(
          rebuyCandidates(transactions: [...history, savings], now: _now)
              .contains(savings),
          isFalse);
    });

    test('needs at least four expenses in the category', () {
      expect(
          rebuyCandidates(
              transactions: [_expense(5, 30), _expense(50, 5)], now: _now),
          isEmpty);
    });

    test('shows at most three, largest first', () {
      final many = [
        for (var day = 20; day < 40; day++) _expense(5, day),
        _expense(31, 4, title: 'a'),
        _expense(32, 5, title: 'b'),
        _expense(33, 6, title: 'c'),
        _expense(34, 7, title: 'd'),
      ];
      expect(rebuyCandidates(transactions: many, now: _now).map((e) => e.title),
          ['d', 'c', 'b']);
    });
  });

  group('stats and hint', () {
    final rated = [
      _expense(10, 10, rebuy: RebuyAnswer.no),
      _expense(20, 11, rebuy: RebuyAnswer.no),
      _expense(30, 12, rebuy: RebuyAnswer.no),
      _expense(5, 13, rebuy: RebuyAnswer.yes),
      _expense(5, 14, rebuy: RebuyAnswer.unsure),
    ];

    test('counts answers and the regretted sum', () {
      final stats = rebuyStats(rated);
      expect(stats.yes, 1);
      expect(stats.unsure, 1);
      expect(stats.no, 3);
      expect(stats.noAmount, 60);
    });

    test('hint needs five ratings with at least half "no"', () {
      final hint = rebuyHint(rated, 'Кафе', _now);
      expect(hint, isNotNull);
      expect(rebuyHintText('Кафе', hint!),
          'Из 5 оценённых покупок в «Кафе» вы не купили бы снова 3');
      expect(rebuyHint(rated.take(4), 'Кафе', _now), isNull);
      expect(rebuyHint(rated, 'Дом', _now), isNull);
    });

    test('mostly happy purchases give no hint', () {
      final happy = [
        _expense(10, 10, rebuy: RebuyAnswer.no),
        _expense(10, 11, rebuy: RebuyAnswer.no),
        for (var i = 0; i < 4; i++)
          _expense(10, 12 + i, rebuy: RebuyAnswer.yes),
      ];
      expect(rebuyHint(happy, 'Кафе', _now), isNull);
    });

    test('old ratings fade after six months', () {
      final old = [
        for (var i = 0; i < 5; i++)
          _expense(10, 200 + i, rebuy: RebuyAnswer.no),
      ];
      expect(rebuyHint(old, 'Кафе', _now), isNull);
    });

    test('rating survives JSON and only applies to expenses', () {
      final restored = MoneyTransaction.fromJson(rated.first.toJson());
      expect(restored.rebuy, RebuyAnswer.no);
      expect(
          MoneyTransaction.fromJson({
            'title': 'Доход',
            'subtitle': '',
            'amount': 10,
            'kind': 'income',
            'rebuy': 'no',
          }).rebuy,
          isNull);
      final plain = MoneyTransaction.fromJson(_expense(5, 1).toJson());
      expect(plain.rebuy, isNull);
      expect(_expense(5, 1).toJson().containsKey('rebuy'), isFalse);
    });

    test('renaming a category keeps the rating', () {
      final renamed = renameCategoryInTransactions(rated, 'Кафе', 'Рестораны');
      expect(renamed.first.rebuy, RebuyAnswer.no);
    });
  });

  group('preferences', () {
    test('round trip', () {
      final prefs = RebuyPreferences(
        enabled: false,
        hintEnabled: false,
        mutedCategories: const {'Дом'},
        dismissedUntil: DateTime(2026, 11, 27),
        shownKeys: const ['a'],
        firstShown: DateTime(2026, 11, 1),
      );
      final restored = RebuyPreferences.fromJson(prefs.toJson());
      expect(restored.enabled, isFalse);
      expect(restored.hintEnabled, isFalse);
      expect(restored.mutedCategories, {'Дом'});
      expect(restored.isDismissed(DateTime(2026, 11, 26)), isTrue);
      expect(restored.isDismissed(DateTime(2026, 11, 28)), isFalse);
      expect(restored.shownKeys, ['a']);
    });

    test('pauses itself when the user rarely answers', () {
      final shown = [for (var i = 0; i < 8; i++) _expense(30.0 + i, 5)];
      var prefs = const RebuyPreferences()
          .withShown(shown.map(rebuyKey), DateTime(2026, 10, 1))!;
      expect(prefs.withShown(shown.map(rebuyKey), _now), isNull);
      expect(prefs.isPaused(shown, _now), isTrue);
      // Too early to judge.
      expect(prefs.isPaused(shown, DateTime(2026, 10, 10)), isFalse);
      // Answering a quarter keeps it running.
      final answered = [
        for (var i = 0; i < 8; i++)
          i < 2 ? shown[i].copyWith(rebuy: RebuyAnswer.yes) : shown[i],
      ];
      expect(prefs.isPaused(answered, _now), isFalse);
      prefs = prefs.resetUsage();
      expect(prefs.isPaused(shown, _now), isFalse);
    });
  });

  testWidgets('card answers and mutes', (tester) async {
    tester.view.physicalSize = const Size(1500, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dinner = _expense(30, 5, title: 'Ужин');
    RebuyAnswer? answered;
    String? muted;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RebuyCard(
          candidates: [dinner],
          onAnswer: (_, answer) => answered = answer,
          onDismiss: () {},
          onMuteCategory: (category) => muted = category,
        ),
      ),
    ));

    expect(find.text('Купили бы снова?'), findsOneWidget);
    expect(find.text('Ужин'), findsOneWidget);
    await tester.tap(find.text('Нет'));
    expect(answered, RebuyAnswer.no);
    await tester.tap(find.text('Не спрашивать про «Кафе»'));
    expect(muted, 'Кафе');
  });

  testWidgets('expense form shows the hint and rates when editing',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 3200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final history = [
      for (var i = 0; i < 5; i++)
        MoneyTransaction(
            'Кафе', '', -10, Icons.local_cafe_rounded, Colors.purple,
            account: 'Карта',
            date: DateTime(now.year, now.month, now.day - 3 - i),
            category: 'Кафе',
            rebuy: i < 3 ? RebuyAnswer.no : RebuyAnswer.yes),
    ];
    final categories = [
      FinanceCategory('Кафе', Icons.local_cafe_rounded, Colors.purple),
    ];
    final accounts = [
      BudgetAccount(
          'Карта', 'Карта', 10, Icons.credit_card_rounded, Colors.amber),
    ];
    Future<TransactionEditorResult?> open(MoneyTransaction? transaction) async {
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
                      accounts: accounts,
                      categories: categories,
                      history: history,
                      rebuyHintEnabled: true,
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
      return result;
    }

    await open(null);
    expect(find.text('Из 5 оценённых покупок в «Кафе» вы не купили бы снова 3'),
        findsOneWidget);
    expect(find.text('Купили бы снова?'), findsNothing);

    // Editing: the hint is gone and the purchase can be rated.
    TransactionEditorResult? result;
    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('edit'),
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
                    accounts: accounts,
                    categories: categories,
                    history: history,
                    rebuyHintEnabled: true,
                    transaction: history.last,
                  ),
                );
              },
              child: const Text('edit'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('edit'));
    await tester.pumpAndSettle();
    expect(find.text('Купили бы снова?'), findsOneWidget);
    await tester.tap(find.text('Нет'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сохранить операцию'));
    await tester.tap(find.text('Сохранить операцию'));
    await tester.pumpAndSettle();
    expect(result!.transaction!.rebuy, RebuyAnswer.no);
  });
}
