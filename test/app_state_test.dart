import 'package:coinly/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestStorage extends app.AppStorage {
  @override
  Future<void> setPin(String pin) async {}

  @override
  Future<bool> verifyPin(String pin) async => true;
}

void main() {
  test('transfer and debt icons survive reload, including old generic icons',
      () {
    final operations = [
      const app.MoneyTransaction(
          'Перевод', '', 25, Icons.swap_horiz_rounded, Colors.amber,
          kind: app.TransactionKind.transfer),
      for (final direction in app.DebtDirection.values)
        app.DebtChange(direction, 'Иван', 100, '').transaction(DateTime(2026)),
    ];
    for (final item in operations) {
      final json = item.toJson();
      expect(app.MoneyTransaction.fromJson(json).icon, item.icon);
      json['icon'] = Icons.payments_rounded.codePoint;
      expect(app.MoneyTransaction.fromJson(json).icon, item.icon);
    }
  });

  test('renamed and removed default categories survive save and restore', () {
    final old = app.AppData.empty();
    old.categories.firstWhere((item) => item.name == 'Игры').name = 'Хобби';
    final legacy = old.toJson()..remove('baseCategoryVersion');
    final migrated = app.AppData.fromJson(legacy);
    expect(migrated.categories.any((item) => item.name == 'Игры'), isFalse);
    migrated.categories.removeWhere((item) => item.name == 'Развлечения');
    final restored = app.AppData.fromJson(migrated.toJson());
    expect(restored.categories.map((item) => item.name),
        migrated.categories.map((item) => item.name));
  });

  testWidgets('reversing a legacy deposit debits only the selected goal',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final budget = app.AppData.empty();
    final wallet = app.BudgetAccount(
        'Карта', 'Карта', 50, Icons.credit_card_rounded, Colors.blue);
    final first = app.SavingsGoal('Отпуск', 200, 80, Colors.amber);
    final second = app.SavingsGoal('Отпуск', 300, 90, Colors.teal);
    budget.accounts.add(wallet);
    budget.goals.addAll([first, second]);
    final deposit = app.goalDepositTransaction(
        second, app.GoalDeposit(25.50, wallet), DateTime.now());
    budget.transactions.add(deposit);
    final storage = _TestStorage();
    await tester.pumpWidget(app.CoinlyApp(
      storage: storage,
      initialData: budget,
      initialCards: const [],
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: true,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Операции'));
    await tester.pumpAndSettle();
    tester
        .widget<app.TransactionsPage>(find.byType(app.TransactionsPage))
        .onEdit(deposit);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Отпуск').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отменить пополнение'));
    await tester.pumpAndSettle();
    final restored = (await storage.loadData())!;
    expect(restored.accounts.single.balance, 75.50);
    expect(restored.goals.map((goal) => goal.saved), [80, 64.50]);
    expect(restored.transactions, isEmpty);
  });

  testWidgets(
      'unlock restores personal data without restarting a finished tour',
      (tester) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final storage = _TestStorage();
    await tester.pumpWidget(app.CoinlyApp(
      storage: storage,
      initialData: null,
      initialCards: null,
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: false,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Ознакомиться с интерфейсом'));
    await tester.pumpAndSettle();
    for (final step in [1, 2, 3, 4, 5, 6]) {
      expect(find.text('$step / 6'), findsOneWidget);
      await tester
          .tapAt(step == 4 ? const Offset(100, 572) : const Offset(155, 150));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Понятно'));
    await tester.pumpAndSettle();
    expect(await storage.interfaceTourInProgress(), isFalse);
    expect(await storage.onboardingCompleted(), isTrue);

    final personal = app.AppData.empty();
    personal.accounts.add(app.BudgetAccount('Кошелёк', 'Наличные', 125,
        Icons.account_balance_wallet_rounded, Colors.teal));
    await storage.saveData(personal);
    await tester
        .widget<app.CoinlyHome>(find.byType(app.CoinlyHome))
        .onSetPin('1234');
    await tester.pump();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    await tester.widget<app.PinGate>(find.byType(app.PinGate)).onUnlock('1234');
    await tester.pumpAndSettle();
    expect(find.text('1 / 6'), findsNothing);
    expect(find.text('Кошелёк'), findsWidgets);
    expect((await storage.loadData())!.accounts.single.balance, 125);
  });
}
