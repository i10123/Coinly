part of '../main.dart';

// Android home-screen widgets: balance, quick add and top categories.
// Values are prepared here as ready-to-show text; the Kotlin providers in
// android/app/src/main/kotlin only place them into their layouts.

const _hiddenAmount = '•••';
const _widgetTopCategories = 3;

/// A widget action requested by a tap, waiting until the home screen is
/// unlocked and able to handle it (for example after the PIN screen).
final _pendingWidgetAction = ValueNotifier<TransactionKind?>(null);

/// Parses links like `coinly://add?kind=expense` sent by the widgets.
TransactionKind? widgetActionFromUri(Uri? uri) {
  if (uri == null || uri.scheme != 'coinly' || uri.host != 'add') return null;
  return switch (uri.queryParameters['kind']) {
    'expense' => TransactionKind.expense,
    'income' => TransactionKind.income,
    'transfer' => TransactionKind.transfer,
    _ => null,
  };
}

/// Plain currency text for widgets: launcher text cannot use the NBRB glyph.
String _widgetCurrency(String currency) => switch (currency) {
      'RUB' => '₽',
      'USD' => r'$',
      'EUR' => '€',
      _ => currency,
    };

/// Everything the widgets display, keyed as the Kotlin providers read it.
Map<String, String> homeWidgetSnapshot({
  required List<MoneyTransaction> transactions,
  required List<FinanceCategory> categories,
  required double balance,
  required String currency,
  required bool hideAmounts,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final range = analyticsRange(AnalyticsPeriod.month, today);
  final month =
      transactions.where((item) => range.contains(_dateOf(item))).toList();
  final income = month
      .where((item) => item.kind == TransactionKind.income)
      .fold<double>(0, (sum, item) => sum + item.amount.abs());
  final expense = month
      .where((item) => item.kind == TransactionKind.expense)
      .fold<double>(0, (sum, item) => sum + item.amount.abs());
  final symbol = _widgetCurrency(currency);
  String amount(double value) =>
      hideAmounts ? _hiddenAmount : '${_money(value)} $symbol';
  final top = expenseCategoryTotals(month, categories)
      .take(_widgetTopCategories)
      .toList();
  final english = _appLanguage == AppLanguage.english;
  return {
    'title_balance': _tr('Общий баланс'),
    'balance': amount(balance),
    'title_income': _tr('Доходы'),
    'income': hideAmounts ? _hiddenAmount : '+ ${_money(income)} $symbol',
    'title_expense': _tr('Расходы'),
    'expense': hideAmounts ? _hiddenAmount : '− ${_money(expense)} $symbol',
    'month': _monthTitle(range.start),
    'title_categories': english ? 'Spending this month' : 'Траты за месяц',
    'empty_categories':
        english ? 'No expenses this month yet' : 'В этом месяце трат пока нет',
    'action_expense': _tr('Расход'),
    'action_income': _tr('Доход'),
    'action_transfer': _tr('Перевод'),
    for (var index = 0; index < _widgetTopCategories; index++) ...{
      'category_${index}_name': index < top.length ? _tr(top[index].name) : '',
      'category_${index}_amount':
          index < top.length ? amount(top[index].amount) : '',
      'category_${index}_color':
          index < top.length ? top[index].color.toARGB32().toString() : '0',
    },
  };
}

bool get _homeWidgetsSupported {
  try {
    return Platform.isAndroid;
  } catch (_) {
    return false;
  }
}

/// Bridge to the Kotlin widget providers (MainActivity.kt, CoinlyWidgets.kt).
const _widgetChannel = MethodChannel('coinly/widgets');

/// Saves the snapshot and asks the launcher to redraw the widgets.
Future<void> syncHomeWidgets(Map<String, String> snapshot) async {
  if (!_homeWidgetsSupported) return;
  try {
    await _widgetChannel.invokeMethod<bool>('update', snapshot);
  } catch (_) {
    // Widgets are optional: a launcher without widget support must not
    // affect saving the budget.
  }
}

void _handleWidgetLink(Object? link) {
  final action =
      widgetActionFromUri(link is String ? Uri.tryParse(link) : null);
  if (action == null) return;
  // Reset first: a ValueNotifier ignores a repeat of the same value.
  _pendingWidgetAction.value = null;
  _pendingWidgetAction.value = action;
}

/// Listens for widget taps for the whole app lifetime.
Future<void> listenForHomeWidgetActions() async {
  if (!_homeWidgetsSupported) return;
  try {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'link') _handleWidgetLink(call.arguments);
    });
    _handleWidgetLink(await _widgetChannel.invokeMethod<String>('initialLink'));
  } catch (_) {
    // No widget bridge on this platform.
  }
}
