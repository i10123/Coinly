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
  testWidgets('the debt page compares two extra-payment scenarios',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app.CoinlyApp(
      storage: _TestStorage(),
      initialData: app.AppData.empty(),
      initialCards: const [],
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: true,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    Future<void> tapLabel(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tapLabel('Я должен');
    await tapLabel('Симулятор погашения кредита');
    final inputs = find.byType(TextFormField);
    for (final (index, value) in ['1200', '0', '12', '150', '100'].indexed) {
      final field = inputs.at(index);
      await tester.ensureVisible(field);
      await tester.pump();
      await tester.enterText(field, value);
    }
    await tapLabel('Рассчитать');
    expect(find.text('Сравнение'), findsOneWidget);
    expect(find.text('Без досрочных взносов'), findsOneWidget);
    expect(find.text('Вариант А'), findsOneWidget);
    expect(find.text('Вариант Б'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('6'), findsWidgets);

    await tapLabel('Один раз');
    expect(find.text('Сравнение'), findsNothing);
    await tapLabel('Рассчитать');
    expect(find.text('11'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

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

  testWidgets('switching tabs keeps the operation search and hidden balance',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final budget = app.AppData.empty();
    budget.accounts.add(app.BudgetAccount(
        'Карта', 'Карта', 50, Icons.credit_card_rounded, Colors.blue));
    await tester.pumpWidget(app.CoinlyApp(
      storage: _TestStorage(),
      initialData: budget,
      initialCards: const [],
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: true,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Скрыть баланс'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Операции').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Кофе');
    await tester.tap(find.text('Главная').last);
    await tester.pumpAndSettle();
    expect(find.text('Баланс скрыт'), findsOneWidget);
    await tester.tap(find.text('Операции').last);
    await tester.pumpAndSettle();
    expect(find.text('Кофе'), findsOneWidget);
  });

  testWidgets('Settings apply the theme transition and localize text actions',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app.CoinlyApp(
      storage: _TestStorage(),
      initialData: app.AppData.empty(),
      initialCards: const [],
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: true,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    final title = find.text('Настройки').last;
    await tester.tap(find.text('Светлая тема'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(Theme.of(tester.element(title)).brightness, Brightness.light);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(title)).brightness, Brightness.light);

    final credit = find.text('создано nifranchin');
    await tester.ensureVisible(credit);
    await tester.pumpAndSettle();
    expect(tester.getCenter(credit).dx,
        closeTo(tester.getCenter(find.byType(AppBar).last).dx, .5));
    final locale = MaterialLocalizations.of(tester.element(title));
    expect(locale.copyButtonLabel, 'Копировать');
    expect(locale.pasteButtonLabel, 'Вставить');

    final language = find.text('Язык интерфейса');
    await tester.ensureVisible(language);
    await tester.pumpAndSettle();
    await tester.tap(language);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('🇷🇺'), findsOneWidget);
    expect(find.text('🇬🇧'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    final settings = tester.element(find.text('Settings').last);
    final english = MaterialLocalizations.of(settings);
    expect(english.copyButtonLabel, 'Copy');
    expect(english.pasteButtonLabel, 'Paste');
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
      if (step == 4) {
        await tester.tap(find.text('Операции').last);
      } else {
        await tester.tapAt(const Offset(155, 150));
      }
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
