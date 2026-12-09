part of '../main.dart';

// Pure finance logic: categories, analytics periods and transaction filters.
// Everything here is free of widgets so it can be covered by unit tests.

/// Restores the expense category for transactions saved before the category
/// was stored separately. Old versions put the category name into the title,
/// and a comment replaced it while keeping the category icon and colour.
List<MoneyTransaction> resolveTransactionCategories(
  List<MoneyTransaction> transactions,
  List<FinanceCategory> categories,
) {
  if (categories.isEmpty) return transactions;
  final names = {for (final category in categories) category.name};
  return transactions.map((transaction) {
    if (transaction.kind != TransactionKind.expense ||
        transaction.category != null) {
      return transaction;
    }
    if (names.contains(transaction.title)) {
      return transaction.copyWith(category: transaction.title);
    }
    final matches = categories
        .where((category) =>
            category.icon.codePoint == transaction.icon.codePoint &&
            category.color.toARGB32() == transaction.color.toARGB32())
        .toList();
    if (matches.length == 1) {
      return transaction.copyWith(category: matches.single.name);
    }
    return transaction;
  }).toList();
}

/// Updates operations after a category was renamed. When the title only
/// repeated the category name (no comment), it follows the new name too.
List<MoneyTransaction> renameCategoryInTransactions(
  List<MoneyTransaction> transactions,
  String previousName,
  String updatedName,
) {
  if (previousName == updatedName) return transactions;
  return transactions.map((transaction) {
    if (transaction.kind != TransactionKind.expense ||
        transaction.categoryName != previousName) {
      return transaction;
    }
    return transaction.copyWith(
      category: updatedName,
      title: transaction.title == previousName ? updatedName : null,
    );
  }).toList();
}

/// Updates savings-goal deposits after a goal was renamed.
List<MoneyTransaction> renameGoalInTransactions(
  List<MoneyTransaction> transactions,
  String previousName,
  String updatedName,
) {
  if (previousName == updatedName) return transactions;
  return transactions.map((transaction) {
    if (transaction.kind != TransactionKind.savings ||
        transaction.goal != previousName) {
      return transaction;
    }
    return transaction.copyWith(
      goal: updatedName,
      title: transaction.title == _goalDepositTitle(previousName)
          ? _goalDepositTitle(updatedName)
          : null,
    );
  }).toList();
}

String _goalDepositTitle(String goalName) => 'В цель: $goalName';

List<MoneyTransaction> _transactionsNewestFirst(
  Iterable<MoneyTransaction> items,
) {
  final dated = [
    for (final (index, item) in items.indexed)
      (date: _dateOf(item), index: index, item: item),
  ]..sort((left, right) {
      final byDate = right.date.compareTo(left.date);
      return byDate == 0 ? left.index.compareTo(right.index) : byDate;
    });
  return dated.map((entry) => entry.item).toList();
}

/// Changes applied to account balances. A debt recorded without an account
/// affects the outstanding debt but leaves account balances unchanged.
Map<String, double> _transactionAccountDeltas(MoneyTransaction transaction) {
  final account = transaction.account;
  final source = transaction.fromAccount;
  if (transaction.kind != TransactionKind.transfer) {
    return {if (account != null) account: transaction.amount};
  }
  if (account == source) return const {};
  return {
    if (source != null) source: -transaction.amount,
    if (account != null) account: transaction.amount,
  };
}

class MonthlyFlowData {
  const MonthlyFlowData(this.month, this.income, this.expense);

  final DateTime month;
  final double income;
  final double expense;
}

({double income, double expense}) _incomeAndExpenses(
  Iterable<MoneyTransaction> transactions,
) {
  var income = 0.0;
  var expense = 0.0;
  for (final transaction in transactions) {
    switch (transaction.kind) {
      case TransactionKind.income:
        income += transaction.amount.abs();
      case TransactionKind.expense:
        expense += transaction.amount.abs();
      case TransactionKind.transfer:
      case TransactionKind.savings:
      case TransactionKind.debt:
        break;
    }
  }
  return (income: income, expense: expense);
}

List<MonthlyFlowData> _monthlyFlow(
  Iterable<MoneyTransaction> transactions,
  DateTime anchorMonth,
) {
  final byMonth = <DateTime, List<MoneyTransaction>>{};
  final first = DateTime(anchorMonth.year, anchorMonth.month - 5);
  final end = DateTime(anchorMonth.year, anchorMonth.month + 1);
  final range = DateRange(first, end);
  for (final transaction in transactions) {
    final date = _dateOf(transaction).toLocal();
    if (!range.contains(date)) continue;
    final month = DateTime(date.year, date.month);
    (byMonth[month] ??= []).add(transaction);
  }
  return List.generate(6, (index) {
    final month = DateTime(first.year, first.month + index);
    final totals = _incomeAndExpenses(byMonth[month] ?? const []);
    return MonthlyFlowData(month, totals.income, totals.expense);
  });
}

typedef _BalanceHistoryPoint = ({DateTime date, double balance});

List<_BalanceHistoryPoint> _buildBalanceHistory(
  Iterable<MoneyTransaction> transactions,
  Set<String> accountNames,
  double currentBalance,
  DateRange range,
) {
  if (accountNames.isEmpty) return const [];
  final daily = <DateTime, double>{};
  var endBalance = currentBalance;
  for (final transaction in transactions) {
    final date = _dateOf(transaction).toLocal();
    if (date.isBefore(range.start)) continue;
    final delta = _transactionAccountDeltas(transaction)
        .entries
        .where((entry) => accountNames.contains(entry.key))
        .fold<double>(0, (total, entry) => total + entry.value);
    if (delta == 0) continue;
    if (date.isBefore(range.end)) {
      final day = DateTime(date.year, date.month, date.day);
      daily.update(day, (value) => value + delta, ifAbsent: () => delta);
    } else {
      endBalance -= delta;
    }
  }
  final lastDay = _shiftDay(range.end, -1);
  final days = daily.keys.toList()..sort();
  var balance = endBalance;
  final history = <_BalanceHistoryPoint>[(date: lastDay, balance: endBalance)];
  // Undo the stored operations from the latest known balance. Manual balance
  // edits do not create a transaction, so they cannot be dated in this chart.
  for (final day in days.reversed) {
    final delta = daily[day]!;
    if (delta == 0) continue;
    if (day != lastDay) history.add((date: day, balance: balance));
    balance -= delta;
  }
  history.add((date: _shiftDay(range.start, -1), balance: balance));
  return history.reversed.toList();
}

DateTime _shiftDay(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

int _elapsedCalendarDays(DateTime start, DateTime end) =>
    DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;

/// Spending of one category over a period.
class ExpenseCategoryData {
  ExpenseCategoryData(
    this.name,
    this.amount,
    this.color, {
    this.icon = Icons.sell_rounded,
    this.count = 0,
  });

  final String name;
  double amount;
  final Color color;
  final IconData icon;
  int count;
}

String _categoryLabel(String name, IconData icon) => switch ((name, icon)) {
      ('Продукты', Icons.shopping_basket_rounded) ||
      ('Транспорт', Icons.directions_car_rounded) ||
      ('Кафе', Icons.local_cafe_rounded) ||
      ('Дом', Icons.home_rounded) ||
      ('Здоровье', Icons.favorite_rounded) ||
      ('Покупки', Icons.shopping_bag_rounded) ||
      ('Игры', Icons.sports_esports_rounded) ||
      ('Развлечения', Icons.celebration_rounded) =>
        _tr(name),
      _ => name,
    };

List<FinanceCategory> _categoriesWithHistory(
  List<FinanceCategory> categories,
  Iterable<MoneyTransaction> transactions,
) {
  final byName = {for (final category in categories) category.name: category};
  for (final transaction in transactions) {
    final name = transaction.categoryName;
    if (name == null || name.isEmpty) continue;
    byName.putIfAbsent(
      name,
      () => FinanceCategory(name, transaction.icon, transaction.color),
    );
  }
  return byName.values.toList();
}

/// Groups expenses by category, largest first. Colours and icons come from
/// the category list; deleted categories keep the look of their operations.
List<ExpenseCategoryData> expenseCategoryTotals(
  Iterable<MoneyTransaction> transactions, [
  List<FinanceCategory> categories = const [],
]) {
  final byName = {for (final category in categories) category.name: category};
  final result = <String, ExpenseCategoryData>{};
  for (final transaction in transactions) {
    if (transaction.kind != TransactionKind.expense) continue;
    final name = transaction.categoryName ?? transaction.title;
    final category = byName[name];
    final entry = result.putIfAbsent(
      name,
      () => ExpenseCategoryData(
        name,
        0,
        category?.color ?? transaction.color,
        icon: category?.icon ?? transaction.icon,
      ),
    );
    entry.amount += transaction.amount.abs();
    entry.count++;
  }
  final sorted = result.values.toList()
    ..sort((left, right) => right.amount.compareTo(left.amount));
  return sorted;
}

/// Total expenses of one category within [range].
double categorySpent(
  Iterable<MoneyTransaction> transactions,
  String categoryName,
  DateRange range,
) =>
    transactions
        .where((item) =>
            item.kind == TransactionKind.expense &&
            item.categoryName == categoryName &&
            range.contains(_dateOf(item)))
        .fold<double>(0, (sum, item) => sum + item.amount.abs());

/// Relative change from [previous] to [current], or null without a baseline.
double? percentChange(double current, double previous) {
  final baseline = (previous * 100).round();
  if (baseline <= 0) return null;
  return ((current * 100).round() - baseline) / baseline * 100;
}

/// A half-open date range: [start] is included, [end] is not.
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start, $end)';
}

enum AnalyticsPeriod {
  week('Неделя'),
  month('Месяц'),
  quarter('Квартал'),
  year('Год');

  const AnalyticsPeriod(this.label);
  final String label;
}

/// The range shown for [period]. Month, quarter and year contain
/// [anchorMonth]; a week is the last seven days of that month, or the last
/// seven days up to today when the month is still in progress.
DateRange analyticsRange(
  AnalyticsPeriod period,
  DateTime anchorMonth, [
  DateTime? now,
]) {
  final year = anchorMonth.year;
  final month = anchorMonth.month;
  switch (period) {
    case AnalyticsPeriod.month:
      return DateRange(DateTime(year, month), DateTime(year, month + 1));
    case AnalyticsPeriod.quarter:
      final first = (month - 1) ~/ 3 * 3 + 1;
      return DateRange(DateTime(year, first), DateTime(year, first + 3));
    case AnalyticsPeriod.year:
      return DateRange(DateTime(year), DateTime(year + 1));
    case AnalyticsPeriod.week:
      final today = (now ?? DateTime.now()).toLocal();
      final monthEnd = DateTime(year, month + 1);
      final end =
          _sameMonth(today, anchorMonth) ? _shiftDay(today, 1) : monthEnd;
      return DateRange(_shiftDay(end, -7), end);
  }
}

/// The range of the same length right before [range].
DateRange previousAnalyticsRange(AnalyticsPeriod period, DateRange range) {
  final start = range.start;
  return switch (period) {
    AnalyticsPeriod.week =>
      DateRange(DateTime(start.year, start.month, start.day - 7), start),
    AnalyticsPeriod.month =>
      DateRange(DateTime(start.year, start.month - 1), start),
    AnalyticsPeriod.quarter =>
      DateRange(DateTime(start.year, start.month - 3), start),
    AnalyticsPeriod.year => DateRange(DateTime(start.year - 1), start),
  };
}

const _quarterNumerals = ['I', 'II', 'III', 'IV'];

/// Short text used after "за" / "for", e.g. "ноя", "7 дней", "IV кв. 2026".
String analyticsPeriodShort(AnalyticsPeriod period, DateRange range) {
  final english = _appLanguage == AppLanguage.english;
  return switch (period) {
    AnalyticsPeriod.week => english ? '7 days' : '7 дней',
    AnalyticsPeriod.month => _monthShort(range.start),
    AnalyticsPeriod.quarter => english
        ? 'Q${(range.start.month - 1) ~/ 3 + 1} ${range.start.year}'
        : '${_quarterNumerals[(range.start.month - 1) ~/ 3]} кв. ${range.start.year}',
    AnalyticsPeriod.year =>
      english ? '${range.start.year}' : '${range.start.year} г.',
  };
}

/// Longer period title, e.g. "ноябрь 2026" or "1–7 ноя.".
String analyticsPeriodTitle(AnalyticsPeriod period, DateRange range) {
  if (period == AnalyticsPeriod.month) return _monthTitle(range.start);
  if (period == AnalyticsPeriod.week) {
    final last = DateTime(range.end.year, range.end.month, range.end.day - 1);
    return '${_shortDate(range.start)} – ${_shortDate(last)}';
  }
  return analyticsPeriodShort(period, range);
}

String _shortDate(DateTime date) {
  const russian = [
    'янв.',
    'фев.',
    'мар.',
    'апр.',
    'мая',
    'июн.',
    'июл.',
    'авг.',
    'сен.',
    'окт.',
    'ноя.',
    'дек.'
  ];
  const english = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return _appLanguage == AppLanguage.english
      ? '${english[date.month - 1]} ${date.day}'
      : '${date.day} ${russian[date.month - 1]}';
}

/// "за прошлую неделю" / "than last month" style comparison label.
String previousPeriodLabel(AnalyticsPeriod period) {
  final english = _appLanguage == AppLanguage.english;
  return switch (period) {
    AnalyticsPeriod.week => english ? 'the previous week' : 'прошлую неделю',
    AnalyticsPeriod.month => english ? 'the previous month' : 'прошлый месяц',
    AnalyticsPeriod.quarter =>
      english ? 'the previous quarter' : 'прошлый квартал',
    AnalyticsPeriod.year => english ? 'the previous year' : 'прошлый год',
  };
}

/// Search and filters of the transaction history.
class TransactionFilter {
  const TransactionFilter({
    this.query = '',
    this.categories = const {},
    this.accounts = const {},
    this.minAmount,
    this.maxAmount,
    this.allTime = false,
  });

  final String query;
  final Set<String> categories;
  final Set<String> accounts;
  final double? minAmount;
  final double? maxAmount;

  /// Searches the whole history instead of the selected month.
  final bool allTime;

  /// Filters other than the text query.
  int get extraFilterCount =>
      (categories.isNotEmpty ? 1 : 0) +
      (accounts.isNotEmpty ? 1 : 0) +
      (minAmount != null || maxAmount != null ? 1 : 0) +
      (allTime ? 1 : 0);

  bool get isActive => query.trim().isNotEmpty || extraFilterCount > 0;

  TransactionFilter copyWith({
    String? query,
    Set<String>? categories,
    Set<String>? accounts,
    double? Function()? minAmount,
    double? Function()? maxAmount,
    bool? allTime,
  }) =>
      TransactionFilter(
        query: query ?? this.query,
        categories: categories ?? this.categories,
        accounts: accounts ?? this.accounts,
        minAmount: minAmount == null ? this.minAmount : minAmount(),
        maxAmount: maxAmount == null ? this.maxAmount : maxAmount(),
        allTime: allTime ?? this.allTime,
      );

  bool matches(MoneyTransaction transaction) {
    if (categories.isNotEmpty &&
        (transaction.kind != TransactionKind.expense ||
            !categories.contains(transaction.categoryName))) {
      return false;
    }
    if (accounts.isNotEmpty &&
        !accounts.contains(transaction.account) &&
        !accounts.contains(transaction.fromAccount)) {
      return false;
    }
    final amount = transaction.amount.abs();
    if (minAmount != null && amount < minAmount! - .001) return false;
    if (maxAmount != null && amount > maxAmount! + .001) return false;
    final needle = _compactSearch(query.trim().toLowerCase());
    if (needle.isEmpty) return true;
    final haystack = <String?>[
      transaction.title,
      _tr(transaction.title),
      transaction.categoryName,
      if (transaction.categoryName != null) _tr(transaction.categoryName!),
      transaction.account,
      transaction.fromAccount,
      transaction.goal,
      transaction.subtitle,
    ];
    return haystack.whereType<String>().any(
              (value) => _compactSearch(value.toLowerCase()).contains(needle),
            ) ||
        _matchesAmount(needle, transaction.amount);
  }
}

final _searchSpaces = RegExp(r'[\s\u00a0\u202f]');
final _amountQuery = RegExp(
  r'^([+−-]?)([\d.,]+)(?:byn|rub|usd|eur|[€$₽\uE901])?$',
);
final _amountSeparators = RegExp(r'[.,]');
final _amountDigits = RegExp(r'\d');

String _compactSearch(String value) => value.replaceAll(_searchSpaces, '');

bool _matchesAmount(String query, double amount) {
  final match = _amountQuery.firstMatch(query);
  if (match == null) return false;
  final sign = match[1];
  if (sign == '+' && amount <= 0) return false;
  if ((sign == '−' || sign == '-') && amount >= 0) return false;
  final parts = match[2]!.split(_amountSeparators);
  final decimal = parts.length > 1 && parts.last.length <= 2;
  final needle = decimal
      ? '${parts.take(parts.length - 1).join()}.${parts.last}'
      : parts.join();
  return _amountDigits.hasMatch(needle) &&
      amount.abs().toStringAsFixed(2).contains(needle);
}

double? _parseAmount(String text) {
  final normalized = text.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}
