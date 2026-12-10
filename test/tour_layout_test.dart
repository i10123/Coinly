import 'package:coinly/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tour can be advanced with large text on a narrow phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app.CoinlyApp(
      storage: app.AppStorage(),
      initialData: null,
      initialCards: null,
      hasPin: false,
      biometricsEnabled: false,
      onboardingCompleted: false,
      initialLanguage: app.AppLanguage.russian,
      initialLockDelay: Duration.zero,
    ));
    await tester.pump(const Duration(seconds: 1));
    final start = find.text('Ознакомиться с интерфейсом');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    final tabTops = [
      for (final label in [
        'Главная',
        'Операции',
        'Счета',
        'Категории',
        'Аналитика'
      ])
        tester
            .getTopLeft(find.byWidgetPredicate((widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == label))
            .dy,
    ];
    expect(tabTops.toSet(), hasLength(1));
    for (var step = 1; step <= 6; step++) {
      expect(find.text('$step / 6'), findsOneWidget);
      final action = step == 4
          ? find.text('Операции').last
          : find.widgetWithText(FilledButton, step == 6 ? 'Понятно' : 'Далее');
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
    }
    expect(find.text('Всё понятно?'), findsOneWidget);
  });

  testWidgets('first launch can be read and skipped in compact landscape',
      (tester) async {
    tester.view.physicalSize = const Size(540, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    bool? tourRequested;
    await tester.pumpWidget(MaterialApp(
      home: app.OnboardingPage(
        language: app.AppLanguage.russian,
        onLanguageChanged: (_) async {},
        onComplete: (startTour) async => tourRequested = startTour,
      ),
    ));
    await tester.ensureVisible(find.text('Как начнём?'));
    await tester.pumpAndSettle();
    expect(find.text('Как начнём?').hitTestable(), findsOneWidget);
    final skip = find.widgetWithText(OutlinedButton, 'Начать с чистого листа');
    await tester.ensureVisible(skip);
    await tester.pumpAndSettle();
    await tester.tap(skip);
    await tester.pump();
    expect(tourRequested, false);
    expect(tester.takeException(), isNull);
  });
}
