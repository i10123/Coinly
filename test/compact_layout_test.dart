import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCompact(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(body: body),
    ));
  }

  final now = DateTime.now();
  final expense = coinly.MoneyTransaction(
      'Продукты', 'Супермаркет', -1234567.89, Icons.shopping_bag, Colors.blue,
      date: now);

  testWidgets('compact analytics gives each large-text metric its own line',
      (tester) async {
    await pumpCompact(
        tester,
        coinly.AnalyticsPage(
            transactions: [expense], balance: 0, accountNames: const {}));
    expect(tester.takeException(), isNull);
    final income = find.text('Доходы').first;
    final expenses = find.text('Расходы').first;
    expect(tester.getTopLeft(expenses).dy,
        greaterThan(tester.getBottomLeft(income).dy));
  });

  testWidgets('Analytics can open the year of an expense made in February',
      (tester) async {
    final earliest = DateTime(now.year - 2, 2, 10);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.AnalyticsPage(
          transactions: [expense.copyWith(date: earliest)],
          balance: 0,
          accountNames: const {},
        ),
      ),
    ));
    await tester.tap(find.text('Год'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '${now.year} г.'));
    await tester.pumpAndSettle();
    expect(find.text('${earliest.year} г.'), findsOneWidget);
  });

  testWidgets(
      'history builds long lists on demand and keeps first tour target mounted',
      (tester) async {
    final tourKey = GlobalKey();
    await pumpCompact(
        tester,
        coinly.TransactionsPage(
          transactions: List.filled(500, expense),
          tourTransactionKey: tourKey,
          onEdit: (_) {},
        ));
    expect(tester.takeException(), isNull);
    expect(tourKey.currentContext, isNotNull);
    expect(find.byType(coinly.TransactionTile).evaluate().length, lessThan(30));
    await tester.scrollUntilVisible(find.byKey(tourKey), 240);
    await tester.drag(
        find.byType(coinly.TransactionsPage), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
