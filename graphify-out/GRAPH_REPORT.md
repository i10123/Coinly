# Graph Report - Coinly  (2026-12-07)


## Как устроен Coinly

Снимок текущей рабочей копии с локальными изменениями. В корпусе 43 файла: приложение и тесты Dart, Android/Kotlin, iOS/Swift, конфигурация Flutter, семь Android XML-файлов, два README и два изображения. Вне выборки остались каталоги сборки, отдельный codex-security-kit, to_delete и сгенерированные ресурсы иконок.

- В [lib/main.dart](../lib/main.dart#L33) объявлены десять part-файлов. Это одна библиотека Dart. CoinlyApp управляет запуском и блокировкой, _CoinlyHomeState — операциями и состоянием экранов, AppData — сериализацией снимка, а AppStorage — сохранением.
- В [lib/main.dart](../lib/main.dart#L1947) _recordTransaction добавляет запись, применяет изменение остатков через _applyTransaction и вызывает _persist. Обычная операция, расход по шаблону и запись долга сходятся в этой точке.
- В [lib/main.dart](../lib/main.dart#L1851) _persist обновляет производные данные и отправляет снимок в очередь локального сохранения. _syncWidgets формирует homeWidgetSnapshot, а syncHomeWidgets отправляет его через coinly/widgets. В [MainActivity.kt](../android/app/src/main/kotlin/com/GoSoftware/coinly/MainActivity.kt#L15) обработчик сохраняет данные и просит Android перерисовать виджеты.
- Обратный поток идёт от QuickAddWidgetProvider через coinly://add?kind=…, MainActivity и _pendingWidgetAction к _handleWidgetAction, который открывает форму операции. При холодном запуске Flutter запрашивает initialLink, при повторном открытии Android отправляет link. [Dart-канал](../lib/src/home_widgets.dart#L81)
- Экспорт и импорт проходят через CoinlyBackup. При восстановлении AppStorage применяет финансовые данные, реквизиты и настройки. [Код резервной копии](../lib/src/backup.dart#L3)

## Точность и затраты

Graphify 0.9.108 разобрал 20 Dart-файлов. Связи канала Flutter–Android, Android-ресурсов и ключевых вызовов добавлены по указанным строкам исходников. Graphify сворачивает повторные связи одной пары узлов, а одноимённые Dart-методы могут объединяться. Граф предназначен для навигации по архитектуре. Все маршруты полезно сверять с привязанными строками, особенно при анализе отдельных одноимённых методов.

Разбор AST использовал 0 модельных токенов. Семантический проход обработал два README и два изображения встроенными агентами. Точный учёт их токенов недоступен. Поле Token cost в машинной части отражает только доступный счётчик Graphify. Каталог **graphify-out/** добавлен в рабочую папку и виден в Git.


## Corpus Check
- Corpus is ~40,381 words - fits in a single context window. You may not need a graph.

## Summary
- 1050 nodes · 1546 edges · 45 communities (20 shown, 25 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 6 edges (avg confidence: 0.95)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Ядро Coinly, состояние и интерфейс
- Виджеты Android и канал Flutter
- Аналитика и фильтры
- Счета и компоненты интерфейса
- Тесты Flutter
- Зависимости и ресурсы Flutter
- Долги
- Локальное хранилище и напоминания
- История операций
- Шаблоны быстрых расходов
- Платформа iOS
- Детали категорий
- Зашифрованные резервные копии
- Пополнение целей
- Нижние шторки
- Состояние экранов и форм
- Блокировка PIN
- Настройки Dart Analyzer
- Навигация
- Отрисовка диаграмм
- Запуск CoinlyApp
- Экран запуска iOS
- AccountsOverviewState
- AddAccountSheetState
- AddTransactionSheetState
- AnalyticsPage
- BalanceCardState
- BalanceGoalsCarouselState
- CategoriesPageState
- CategoryManagerSheetState
- EditAccountSheetState
- ExitGuardState
- ExpenseBreakdownCardState
- ExpiryDateInputFormatter
- MonthlyFlowChartState
- OnboardingPageState
- PinCellsFieldState
- PressScaleState
- SavingsGoalSheetState
- SettingsPageState

## God Nodes (most connected - your core abstractions)
1. `dependencies` - 12 edges
2. `CoinlyWidgets` - 7 edges
3. `MainActivity` - 7 edges
4. `QuickAddWidgetProvider` - 6 edges
5. `_PinLockTimer` - 6 edges
6. `_recordTransaction` - 6 edges
7. `flutter_launcher_icons` - 6 edges
8. `Coinly` - 6 edges
9. `BalanceWidgetProvider` - 5 edges
10. `CategoriesWidgetProvider` - 5 edges

## Surprising Connections (you probably didn't know these)
- `Виджеты Android` --documents--> `CoinlyWidgets`  [INFERRED]
  README.md → android/app/src/main/kotlin/com/GoSoftware/coinly/CoinlyWidgets.kt
- `Аналитика` --documents--> `AnalyticsPage`  [INFERRED]
  README.md → lib/main.dart
- `Зашифрованная резервная копия JSON` --documents--> `CoinlyBackup`  [INFERRED]
  README.md → lib/src/backup.dart
- `Операции` --documents--> `MoneyTransaction`  [INFERRED]
  README.md → lib/main.dart
- `Локальное хранение` --documents--> `AppStorage`  [INFERRED]
  README.md → lib/main.dart

## Import Cycles
- None detected.

## Communities (45 total, 25 thin omitted)

### Community 0 - "Ядро Coinly, состояние и интерфейс"
Cohesion: 0.00
Nodes (420): _accountByName, AccountEditResult, _accountRow, _activateTourStep, _addAccount, _addCard, _addGoal, _additionalBaseCategories (+412 more)

### Community 1 - "Виджеты Android и канал Flutter"
Cohesion: 0.06
Nodes (28): BalanceWidgetProvider, CategoriesWidgetProvider, CoinlyWidgets, QuickAddWidgetProvider, text(), MainActivity, _handleWidgetLink, _hiddenAmount (+20 more)

### Community 2 - "Аналитика и фильтры"
Cohesion: 0.04
Nodes (55): AnalyticsPeriod, analyticsPeriodShort, analyticsPeriodTitle, analyticsRange, byName, categorySpent, contains, count (+47 more)

### Community 3 - "Счета и компоненты интерфейса"
Cohesion: 0.04
Nodes (46): AccountCard, AccountChoiceGroup, _AccountOverviewCard, AccountPickerSheet, AccountsPage, ActionTile, _BottomSheetSelectField, BudgetBar (+38 more)

### Community 4 - "Тесты Flutter"
Cohesion: 0.06
Nodes (31): GoalDeposit, AppData, TransactionEditorResult, _expense, main, main, _cafe, _expense (+23 more)

### Community 5 - "Зависимости и ресурсы Flutter"
Cohesion: 0.05
Nodes (40): Coinly app logo (384 px), Coinly launcher icon source (1024 px), LaunchSplashPage, dependencies, crypto, cryptography, file_picker, flutter (+32 more)

### Community 6 - "Долги"
Cohesion: 0.05
Nodes (40): _add, _ascending, cents, DebtChange, _DebtDashboardCards, _debtDateLabel, DebtDirection, _DebtForm (+32 more)

### Community 7 - "Локальное хранилище и напоминания"
Cohesion: 0.05
Nodes (39): busyDays, DailyReminder, _dayKey, days, _defaultReminderMinutes, _generation, _initialize, _plugin (+31 more)

### Community 8 - "История операций"
Cohesion: 0.07
Nodes (29): _apply, _filter, _headerButton, _openFilters, _resetFilters, _searchController, _searchOpen, selectedType (+21 more)

### Community 9 - "Шаблоны быстрых расходов"
Cohesion: 0.08
Nodes (26): confirming, QuickExpense, _QuickExpenseAction, _QuickExpenseForm, _QuickExpenseFormState, _QuickExpenseStrip, _selectAccount, _selectCategory (+18 more)

### Community 10 - "Платформа iOS"
Cohesion: 0.09
Nodes (6): Flutter, AppDelegate, SceneDelegate, RunnerTests, UIKit, XCTest

### Community 11 - "Детали категорий"
Cohesion: 0.09
Nodes (22): CategoryDetailsPage, _CategoryDetailsPageState, CategorySpendingTile, _comparison, last, lastTwo, _openCategoryDetails, _operationsCountLabel (+14 more)

### Community 12 - "Зашифрованные резервные копии"
Cohesion: 0.10
Nodes (21): _BackupPasswordDialog, _BackupPasswordDialogState, _cipher, CoinlyBackup, creating, decrypt, encrypt, _form (+13 more)

### Community 13 - "Пополнение целей"
Cohesion: 0.15
Nodes (13): GoalDepositSheet, _GoalDepositSheetState, goalDepositTransaction, account, accounts, amount, build, createState (+5 more)

### Community 14 - "Нижние шторки"
Cohesion: 0.15
Nodes (12): detail, _OptionIcon, _pickCoinlyAccount, _SheetOption, _SheetPrimaryButton, trailing, build, color (+4 more)

### Community 15 - "Состояние экранов и форм"
Cohesion: 0.20
Nodes (9): _DebtsPage, _DebtsPageState, CardDetailsFormSheet, _CardDetailsFormSheetState, CoinlyHome, _CoinlyHomeState, PinChangePage, PinGate (+1 more)

### Community 16 - "Блокировка PIN"
Cohesion: 0.43
Nodes (6): BalanceChart, _BalanceChartState, _PinChangePageState, _PinGateState, _PinLockTimer, _PinRemovalPageState

### Community 17 - "Настройки Dart Analyzer"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 18 - "Навигация"
Cohesion: 0.40
Nodes (3): AppPageRoute, _openDebts, _openSettings

### Community 19 - "Отрисовка диаграмм"
Cohesion: 0.50
Nodes (3): _DonutPainter, _LinePainter, _TourSpotlightPainter

## Knowledge Gaps
- **457 isolated node(s):** `XCTest`, `AppLanguage`, `SelectorOption`, `MonthlyFlowData`, `_BalanceHistoryPoint` (+452 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 572 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **25 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `LaunchSplashPage` connect `Зависимости и ресурсы Flutter` to `Ядро Coinly, состояние и интерфейс`, `Счета и компоненты интерфейса`?**
  _High betweenness centrality (0.081) - this node is a cross-community bridge._
- **What connects `XCTest`, `AppLanguage`, `SelectorOption` to the rest of the system?**
  _457 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Ядро Coinly, состояние и интерфейс` be split into smaller, more focused modules?**
  _Cohesion score 0.004158004158004158 - nodes in this community are weakly interconnected._
- **Should `Виджеты Android и канал Flutter` be split into smaller, more focused modules?**
  _Cohesion score 0.05632360471070148 - nodes in this community are weakly interconnected._
- **Should `Аналитика и фильтры` be split into smaller, more focused modules?**
  _Cohesion score 0.03571428571428571 - nodes in this community are weakly interconnected._
- **Should `Счета и компоненты интерфейса` be split into smaller, more focused modules?**
  _Cohesion score 0.0425531914893617 - nodes in this community are weakly interconnected._
- **Should `Тесты Flutter` be split into smaller, more focused modules?**
  _Cohesion score 0.05893719806763285 - nodes in this community are weakly interconnected._