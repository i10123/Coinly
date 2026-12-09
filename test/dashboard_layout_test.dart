import 'package:coinly/main.dart' as coinly;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Many savings goals fit a narrow dashboard during swipes',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 280,
          child: coinly.BalanceGoalsCarousel(
            balance: 100,
            monthChange: 0,
            goals: List.generate(
              100,
              (i) => coinly.SavingsGoal('Goal $i', 50, 20, Colors.blue),
            ),
            onAddGoal: () {},
            onEditGoal: (_) {},
            onShowAccounts: () {},
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(PageView), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(find.text('Goal 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quick actions build visible templates and dispatch a tap',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final templates = List.generate(
      500,
      (i) => coinly.QuickExpense('Template $i', 999999999.99, null, 'Food'),
    );
    coinly.QuickExpense? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: coinly.DashboardPage(
          balance: 0,
          transactions: const [],
          accounts: const [],
          goals: const [],
          quickExpenses: templates,
          categories: const [],
          onOpenDebts: (_) {},
          scrollController: scroll,
          onAdd: (_) {},
          onAccountTap: (_) {},
          onAddQuickExpense: () {},
          onRunQuickExpense: (item) => tapped = item,
          onAddGoal: () {},
          onEditGoal: (_) {},
          onShowAll: () {},
          onShowAccounts: () {},
          onSettings: () {},
        ),
      ),
    ));
    await tester.ensureVisible(find.text('Template 0'));
    await tester.tap(find.text('Template 0'));
    expect(tapped, same(templates.first));
    expect(find.text('Template 499', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
