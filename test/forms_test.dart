import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'dart:ui' show SemanticsAction;

import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

Future<void> _openForm<T>(
  WidgetTester tester,
  Widget form,
  ValueChanged<T?> onResult,
) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            final result = await showModalBottomSheet<T>(
              context: context,
              isScrollControlled: true,
              builder: (_) => SingleChildScrollView(child: form),
            );
            onResult(result);
          },
          child: const Text('Open form'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open form'));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

coinly.BudgetAccount _account(double balance) => coinly.BudgetAccount(
      'Карта',
      'Карта',
      balance,
      Icons.credit_card_rounded,
      Colors.orange,
    );

coinly.SavingsGoal _goal(double target, double saved) =>
    coinly.SavingsGoal('Поездка', target, saved, Colors.teal);

void main() {
  testWidgets('a receipt fills only the amount and requires account selection',
      (tester) async {
    const channel = MethodChannel('coinly/receipt_ocr');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'detectCodes') {
        return <String>[];
      }
      return 'Магазин Лавка\n06.12.2024\nИТОГО 11,30';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    coinly.TransactionEditorResult? saved;
    await _openForm(
      tester,
      coinly.AddTransactionSheet(
        initial: coinly.TransactionKind.expense,
        accounts: [_account(50)],
        categories: coinly.AppData.empty().categories,
        receiptPhoto: XFile('test-receipt.jpg'),
      ),
      (coinly.TransactionEditorResult? result) => saved = result,
    );

    expect(find.text('11,30'), findsOneWidget);
    expect(find.text('Лавка'), findsNothing);
    expect(find.text('Сегодня'), findsOneWidget);
    expect(
        tester
            .widgetList<coinly.AccountChoiceGroup>(
              find.byType(coinly.AccountChoiceGroup),
            )
            .single
            .selected,
        isNull);
    await _tapText(tester, 'Сохранить операцию');
    expect(find.text('Выберите счёт для расхода'), findsOneWidget);
    expect(saved, isNull);
    await _tapText(tester, 'Карта');
    await _tapText(tester, 'Сохранить операцию');
    expect(saved?.transaction?.account, 'Карта');
    expect(saved?.transaction?.amount, -11.30);
    expect(saved?.transaction?.title,
        coinly.AppData.empty().categories.first.name);
    expect(DateUtils.dateOnly(saved!.transaction!.date!),
        DateUtils.dateOnly(DateTime.now()));
  });

  testWidgets('A negative account balance can be edited with cents',
      (tester) async {
    coinly.AccountEditResult? saved;
    await _openForm<coinly.AccountEditResult>(
      tester,
      coinly.EditAccountSheet(
          account: _account(-12.34), existingNames: const []),
      (result) => saved = result,
    );

    await tester.enterText(find.byType(TextField).at(1), '-12,39');
    await _tapText(tester, 'Сохранить');

    expect(saved?.balance, -12.39);
  });

  testWidgets('Goal creation rejects a duplicate with different case or spaces',
      (tester) async {
    coinly.SavingsGoal? saved;
    await _openForm<coinly.SavingsGoal>(
      tester,
      const coinly.SavingsGoalSheet(existingNames: ['  Поездка  ']),
      (result) => saved = result,
    );

    await tester.enterText(find.byType(TextField).first, 'поездка');
    await tester.enterText(find.byType(TextField).at(1), '100,00');
    await _tapText(tester, 'Добавить цель');

    expect(find.text('Цель с таким названием уже есть'), findsOneWidget);
    expect(saved, isNull);
  });

  testWidgets('An unchanged legacy name and saved amount can be edited',
      (tester) async {
    coinly.SavingsGoal? saved;
    await _openForm<coinly.SavingsGoal>(
      tester,
      coinly.SavingsGoalSheet(
        goal: _goal(100, 1),
        existingNames: const ['Поездка'],
        minimumSaved: 10,
      ),
      (result) => saved = result,
    );

    await tester.enterText(find.byType(TextField).at(1), '120,50');
    await _tapText(tester, 'Сохранить');

    expect(saved?.name, 'Поездка');
    expect(saved?.target, 120.5);
    expect(saved?.saved, 1);
  });

  testWidgets('Goal amounts respect recorded deposits to the cent',
      (tester) async {
    coinly.SavingsGoal? saved;
    await _openForm<coinly.SavingsGoal>(
      tester,
      coinly.SavingsGoalSheet(
        goal: _goal(100, 0.5),
        existingNames: const [],
        minimumSaved: 0.1 + 0.2,
      ),
      (result) => saved = result,
    );

    final amount = find.byType(TextField).at(2);
    await tester.enterText(amount, '0,29');
    await _tapText(tester, 'Сохранить');

    expect(
      find.text('Накоплено меньше суммы пополнений со счетов'),
      findsOneWidget,
    );
    expect(saved, isNull);

    await tester.enterText(amount, '0,30');
    await _tapText(tester, 'Сохранить');

    expect(saved?.saved, 0.3);
  });

  testWidgets('Goal deposit prefill compares the exact currency amount',
      (tester) async {
    await _openForm<coinly.GoalDeposit>(
      tester,
      coinly.GoalDepositSheet(goal: _goal(0.4, 0.3), accounts: [_account(0.1)]),
      (_) {},
    );

    final amount = tester.widget<TextField>(find.byType(TextField));
    expect(amount.controller?.text, '0,10');
  });

  testWidgets('The date picker opens for an imported operation before 2020',
      (tester) async {
    final date = DateTime(2018, 3, 5);
    final account = _account(10);
    final transaction = coinly.MoneyTransaction(
      'Доход',
      '',
      10,
      Icons.credit_card_rounded,
      Colors.orange,
      kind: coinly.TransactionKind.income,
      account: account.name,
      date: date,
    );
    await _openForm<coinly.TransactionEditorResult>(
      tester,
      coinly.AddTransactionSheet(
        initial: transaction.kind,
        accounts: [account],
        categories: [
          coinly.FinanceCategory('Покупки', Icons.wallet, Colors.orange)
        ],
        transaction: transaction,
      ),
      (_) {},
    );

    final dateButton = find.byIcon(LucideIcons.calendar);
    await tester.ensureVisible(dateButton);
    await tester.tap(dateButton);
    await tester.pumpAndSettle();

    final picker =
        tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(picker.initialDate, date);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Editing an expense keeps a category removed from the catalog',
      (tester) async {
    final account = _account(10);
    final transaction = coinly.MoneyTransaction(
      'Кофе',
      '',
      -5,
      Icons.local_cafe_rounded,
      Colors.orange,
      account: account.name,
      category: 'Старая категория',
    );
    coinly.TransactionEditorResult? result;
    await _openForm<coinly.TransactionEditorResult>(
      tester,
      coinly.AddTransactionSheet(
        initial: transaction.kind,
        accounts: [account],
        categories: [
          coinly.FinanceCategory('Покупки', Icons.wallet, Colors.orange)
        ],
        transaction: transaction,
      ),
      (value) => result = value,
    );
    final save = find.text('Сохранить операцию');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(result?.transaction?.categoryName, 'Старая категория');
  });

  testWidgets('PIN exposes an editable obscured field to accessibility',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.PinCellsField(controller: controller, onSubmitted: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();
    final field =
        tester.getSemantics(find.byType(TextField)).getSemanticsData();
    semantics.dispose();
    expect(field.label, contains('PIN'));
    expect(field.flagsCollection.isObscured, isTrue);
    expect(field.hasAction(SemanticsAction.setText), isTrue);
  });
}
