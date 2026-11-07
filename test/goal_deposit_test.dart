import 'package:coinly/main.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final card = BudgetAccount(
      'Карта', 'Карта', 500, Icons.credit_card_rounded, Colors.amber);
  final cash = BudgetAccount('Наличные', 'Кошелёк', 0,
      Icons.account_balance_wallet_rounded, Colors.green);

  test('deposit becomes a savings operation that lowers the account', () {
    final goal = SavingsGoal('Отпуск', 1000, 200, Colors.teal);
    final transaction = goalDepositTransaction(
        goal, GoalDeposit(150, card), DateTime(2026, 11, 7));

    expect(transaction.kind, TransactionKind.savings);
    expect(transaction.amount, -150);
    expect(transaction.account, 'Карта');
    expect(transaction.goal, 'Отпуск');
    expect(transaction.categoryName, isNull);

    final restored = MoneyTransaction.fromJson(transaction.toJson());
    expect(restored.kind, TransactionKind.savings);
    expect(restored.goal, 'Отпуск');
  });

  test('renaming a goal updates its deposits', () {
    final goal = SavingsGoal('Отпуск', 1000, 200, Colors.teal);
    final deposit = goalDepositTransaction(
        goal, GoalDeposit(150, card), DateTime(2026, 11, 7));
    final renamed = renameGoalInTransactions([deposit], 'Отпуск', 'Море');

    expect(renamed.single.goal, 'Море');
    expect(renamed.single.title, 'В цель: Море');
  });

  testWidgets('deposit sheet suggests the remaining amount and returns it',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    GoalDeposit? result;
    final goal = SavingsGoal('Отпуск', 1000, 800, Colors.teal);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<GoalDeposit>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) =>
                      GoalDepositSheet(goal: goal, accounts: [cash, card]),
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

    // The account with money is preselected and the rest of the goal fits.
    expect(find.text('200,00'), findsOneWidget);
    await tester.ensureVisible(find.text('Отложить'));
    await tester.tap(find.text('Отложить'));
    await tester.pumpAndSettle();

    expect(result!.amount, 200);
    expect(result!.account, card);
  });

  test('balance history treats deposits as money leaving accounts', () {
    // Monthly flow and category totals ignore deposits.
    final goal = SavingsGoal('Отпуск', 1000, 0, Colors.teal);
    final deposit = goalDepositTransaction(
        goal, GoalDeposit(100, card), DateTime(2026, 11, 7));
    expect(expenseCategoryTotals([deposit]), isEmpty);
    expect(const TransactionFilter(query: 'отпуск').matches(deposit), isTrue);
  });
}
