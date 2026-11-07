part of '../main.dart';

// "Купили бы снова?" — delayed reflection on notable purchases.
// A few days after an unusually large expense the home screen asks whether
// the user would buy it again. The answers come back as a quiet hint when a
// new expense is entered in a category the user often regrets.

enum RebuyAnswer {
  yes('Да'),
  unsure('Не уверен'),
  no('Нет');

  const RebuyAnswer(this.label);
  final String label;

  static RebuyAnswer? fromName(Object? name) {
    for (final answer in values) {
      if (answer.name == name) return answer;
    }
    return null;
  }
}

const _rebuyMinAgeDays = 3;
const _rebuyMaxAgeDays = 14;
const _rebuyMinCategoryExpenses = 4;
const _rebuyMaxCards = 3;
const _rebuyHintMinRated = 5;
const _rebuyHistoryDays = 183;

DateTime _calendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

/// Recognises an operation between launches. Only the date and the amount
/// are used: renaming a category or an account must not change the key.
String rebuyKey(MoneyTransaction transaction) =>
    '${_dateOf(transaction).toIso8601String()}|'
    '${transaction.amount.toStringAsFixed(2)}';

/// The 75th percentile of [values] (nearest-rank).
double _percentile75(List<double> values) {
  final sorted = [...values]..sort();
  final rank = (sorted.length * .75).ceil() - 1;
  return sorted[rank.clamp(0, sorted.length - 1)];
}

/// Up to three recent, unusually large, unrated expenses to ask about.
List<MoneyTransaction> rebuyCandidates({
  required Iterable<MoneyTransaction> transactions,
  required DateTime now,
  Set<String> mutedCategories = const {},
  int max = _rebuyMaxCards,
}) {
  final today = _calendarDay(now);
  final historyStart =
      DateTime(today.year, today.month, today.day - _rebuyHistoryDays);
  final amountsByCategory = <String, List<double>>{};
  for (final transaction in transactions) {
    final category = transaction.categoryName;
    if (category == null || _dateOf(transaction).isBefore(historyStart)) {
      continue;
    }
    amountsByCategory.putIfAbsent(category, () => []).add(
          transaction.amount.abs(),
        );
  }
  final thresholds = {
    for (final entry in amountsByCategory.entries)
      if (entry.value.length >= _rebuyMinCategoryExpenses)
        entry.key: _percentile75(entry.value),
  };
  final candidates = transactions.where((transaction) {
    final category = transaction.categoryName;
    if (category == null ||
        transaction.rebuy != null ||
        mutedCategories.contains(category)) {
      return false;
    }
    final threshold = thresholds[category];
    if (threshold == null || transaction.amount.abs() < threshold) return false;
    final age = today.difference(_calendarDay(_dateOf(transaction))).inDays;
    return age >= _rebuyMinAgeDays && age <= _rebuyMaxAgeDays;
  }).toList()
    ..sort((left, right) => right.amount.abs().compareTo(left.amount.abs()));
  return candidates.take(max).toList();
}

class RebuyStats {
  const RebuyStats({
    this.yes = 0,
    this.unsure = 0,
    this.no = 0,
    this.noAmount = 0,
  });

  final int yes;
  final int unsure;
  final int no;

  /// Spent on purchases the user would not repeat.
  final double noAmount;

  int get rated => yes + unsure + no;
}

RebuyStats rebuyStats(
  Iterable<MoneyTransaction> transactions, {
  String? category,
  DateRange? range,
}) {
  var yes = 0, unsure = 0, no = 0;
  var noAmount = 0.0;
  for (final transaction in transactions) {
    final answer = transaction.rebuy;
    if (answer == null || transaction.kind != TransactionKind.expense) continue;
    if (category != null && transaction.categoryName != category) continue;
    if (range != null && !range.contains(_dateOf(transaction))) continue;
    switch (answer) {
      case RebuyAnswer.yes:
        yes++;
      case RebuyAnswer.unsure:
        unsure++;
      case RebuyAnswer.no:
        no++;
        noAmount += transaction.amount.abs();
    }
  }
  return RebuyStats(yes: yes, unsure: unsure, no: no, noAmount: noAmount);
}

/// Counts for the hint in the expense form, or null when there is not enough
/// evidence: at least five rated purchases in the last six months, at least
/// half of them answered "no".
RebuyStats? rebuyHint(
  Iterable<MoneyTransaction> transactions,
  String category,
  DateTime now,
) {
  final today = _calendarDay(now);
  final stats = rebuyStats(
    transactions,
    category: category,
    range: DateRange(
      DateTime(today.year, today.month, today.day - _rebuyHistoryDays),
      DateTime(today.year, today.month, today.day + 1),
    ),
  );
  if (stats.rated < _rebuyHintMinRated || stats.no * 2 < stats.rated) {
    return null;
  }
  return stats;
}

String rebuyHintText(String category, RebuyStats stats) => _appLanguage ==
        AppLanguage.english
    ? 'You would not buy again ${stats.no} of ${stats.rated} rated purchases in “${_tr(category)}”'
    : 'Из ${stats.rated} оценённых покупок в «$category» '
        'вы не купили бы снова ${stats.no}';

/// Local settings and usage of the feature (never leaves the device).
class RebuyPreferences {
  const RebuyPreferences({
    this.enabled = true,
    this.hintEnabled = true,
    this.mutedCategories = const {},
    this.dismissedUntil,
    this.shownKeys = const [],
    this.firstShown,
  });

  final bool enabled;
  final bool hintEnabled;
  final Set<String> mutedCategories;
  final DateTime? dismissedUntil;

  /// Operations that have appeared on the card, to measure engagement.
  final List<String> shownKeys;
  final DateTime? firstShown;

  static const _maxShownKeys = 200;

  RebuyPreferences copyWith({
    bool? enabled,
    bool? hintEnabled,
    Set<String>? mutedCategories,
    DateTime? Function()? dismissedUntil,
    List<String>? shownKeys,
    DateTime? Function()? firstShown,
  }) =>
      RebuyPreferences(
        enabled: enabled ?? this.enabled,
        hintEnabled: hintEnabled ?? this.hintEnabled,
        mutedCategories: mutedCategories ?? this.mutedCategories,
        dismissedUntil:
            dismissedUntil == null ? this.dismissedUntil : dismissedUntil(),
        shownKeys: shownKeys ?? this.shownKeys,
        firstShown: firstShown == null ? this.firstShown : firstShown(),
      );

  /// Remembers newly shown operations; returns null when nothing changed.
  RebuyPreferences? withShown(Iterable<String> keys, DateTime now) {
    final fresh = keys.where((key) => !shownKeys.contains(key)).toList();
    if (fresh.isEmpty) return null;
    final all = [...shownKeys, ...fresh];
    return copyWith(
      shownKeys: all.length > _maxShownKeys
          ? all.sublist(all.length - _maxShownKeys)
          : all,
      firstShown: () => firstShown ?? now,
    );
  }

  /// Starts measuring from scratch, e.g. after the user re-enables the card.
  RebuyPreferences resetUsage() =>
      copyWith(shownKeys: const [], firstShown: () => null);

  /// The card pauses itself when, after four weeks and at least six shown
  /// purchases, fewer than a quarter of them were answered.
  bool isPaused(Iterable<MoneyTransaction> transactions, DateTime now) {
    final since = firstShown;
    if (since == null || shownKeys.length < 6) return false;
    if (now.difference(since).inDays < 28) return false;
    final shown = shownKeys.toSet();
    final rated = transactions
        .where((item) => item.rebuy != null && shown.contains(rebuyKey(item)))
        .length;
    return rated * 4 < shown.length;
  }

  bool isDismissed(DateTime now) =>
      dismissedUntil != null && now.isBefore(dismissedUntil!);

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hintEnabled': hintEnabled,
        'muted': mutedCategories.toList(),
        'dismissedUntil': dismissedUntil?.toIso8601String(),
        'shown': shownKeys,
        'firstShown': firstShown?.toIso8601String(),
      };

  factory RebuyPreferences.fromJson(Map<String, dynamic> json) =>
      RebuyPreferences(
        enabled: json['enabled'] as bool? ?? true,
        hintEnabled: json['hintEnabled'] as bool? ?? true,
        mutedCategories: {
          for (final item in json['muted'] as List? ?? const [])
            if (item is String) item,
        },
        dismissedUntil:
            DateTime.tryParse(json['dismissedUntil'] as String? ?? ''),
        shownKeys: [
          for (final item in json['shown'] as List? ?? const [])
            if (item is String) item,
        ],
        firstShown: DateTime.tryParse(json['firstShown'] as String? ?? ''),
      );
}

/// Answers for a category or period, with the money the user would not
/// spend again.
class RebuySummaryCard extends StatelessWidget {
  const RebuySummaryCard({super.key, required this.stats, this.total});

  final RebuyStats stats;

  /// All expenses of the period, to show the regretted share.
  final double? total;

  @override
  Widget build(BuildContext context) {
    final english = _appLanguage == AppLanguage.english;
    final share = total == null || total! <= 0
        ? null
        : _percentLabel(stats.noAmount / total! * 100);
    return _Card(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Купили бы снова?',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(children: [
            for (final (answer, count, color) in [
              (RebuyAnswer.yes, stats.yes, _mint),
              (RebuyAnswer.unsure, stats.unsure, _amber),
              (RebuyAnswer.no, stats.no, _coral),
            ])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(answer.label,
                        style: const TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('$count',
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 17)),
                  ],
                ),
              ),
          ]),
          if (stats.noAmount > 0) ...[
            const SizedBox(height: 12),
            MoneyText(
              '${english ? 'Would not buy again' : 'Не купили бы снова'}: '
              '${_money(stats.noAmount)}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            if (share != null)
              Text(
                english
                    ? '$share of all expenses in this period'
                    : '$share от всех расходов за период',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
          ],
        ],
      ),
    );
  }
}

/// Home-screen card with up to three purchases to rate.
class RebuyCard extends StatelessWidget {
  const RebuyCard({
    super.key,
    required this.candidates,
    required this.onAnswer,
    required this.onDismiss,
    required this.onMuteCategory,
  });

  final List<MoneyTransaction> candidates;
  final void Function(MoneyTransaction transaction, RebuyAnswer answer)
      onAnswer;
  final VoidCallback onDismiss;
  final ValueChanged<String> onMuteCategory;

  @override
  Widget build(BuildContext context) {
    final english = _appLanguage == AppLanguage.english;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          title: 'Купили бы снова?',
          action: 'Скрыть',
          onTap: onDismiss,
        ),
        const Text(
          'Крупные покупки последних дней. Ответ поможет замечать импульсивные траты.',
          style: TextStyle(color: _muted, fontSize: 12, height: 1.35),
        ),
        const SizedBox(height: 10),
        ...candidates.expand((transaction) => [
              _Card(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TransactionTile(item: transaction),
                    PillSelector<RebuyAnswer?>(
                      value: null,
                      onChanged: (answer) {
                        if (answer != null) onAnswer(transaction, answer);
                      },
                      options: RebuyAnswer.values
                          .map((answer) => SelectorOption<RebuyAnswer?>(
                              answer, answer.label))
                          .toList(),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () =>
                            onMuteCategory(transaction.categoryName!),
                        style: TextButton.styleFrom(
                          foregroundColor: _muted,
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        child: Text(english
                            ? 'Don’t ask about “${_tr(transaction.categoryName!)}”'
                            : 'Не спрашивать про «${transaction.categoryName}»'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ]),
      ],
    );
  }
}
