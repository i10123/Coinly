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
  if (previous <= 0) return null;
  return (current - previous) / previous * 100;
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
      final today = now ?? DateTime.now();
      final monthEnd = DateTime(year, month + 1);
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      final end = tomorrow.isBefore(monthEnd) ? tomorrow : monthEnd;
      return DateRange(DateTime(end.year, end.month, end.day - 7), end);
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
    final needle = query.trim().toLowerCase();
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
      amount.toStringAsFixed(2).replaceAll('.', ','),
    ];
    final normalizedNeedle = needle.replaceAll('.', ',').replaceAll(' ', '');
    return haystack.any((value) {
      if (value == null) return false;
      final lower = value.toLowerCase();
      return lower.contains(needle) ||
          lower.replaceAll(' ', '').contains(normalizedNeedle);
    });
  }
}

double? _parseAmount(String text) {
  final normalized = text.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}
