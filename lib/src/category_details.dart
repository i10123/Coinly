part of '../main.dart';

String _percentLabel(double percentage) {
  if (percentage > 0 && percentage < 1) return '<1%';
  return '${percentage.round()}%';
}

/// "3 операции" / "3 transactions".
String _operationsCountLabel(int count) {
  if (_appLanguage == AppLanguage.english) {
    return count == 1 ? '1 transaction' : '$count transactions';
  }
  final lastTwo = count % 100;
  final last = count % 10;
  final word = lastTwo >= 11 && lastTwo <= 14
      ? 'операций'
      : last == 1
          ? 'операция'
          : last >= 2 && last <= 4
              ? 'операции'
              : 'операций';
  return '$count $word';
}

Future<void> _openCategoryDetails(
  BuildContext context, {
  required String name,
  required IconData icon,
  required Color color,
  required List<MoneyTransaction> transactions,
  required AnalyticsPeriod period,
  required DateRange range,
  Future<void> Function(MoneyTransaction transaction)? onEditTransaction,
}) =>
    Navigator.of(context).push(AppPageRoute<void>(
      builder: (_) => CategoryDetailsPage(
        name: name,
        icon: icon,
        color: color,
        transactions: transactions,
        period: period,
        range: range,
        onEditTransaction: onEditTransaction,
      ),
    ));

/// A category row with its spending, used under the analytics donut.
class CategorySpendingTile extends StatelessWidget {
  const CategorySpendingTile({
    super.key,
    required this.category,
    required this.total,
    required this.onTap,
  });

  final ExpenseCategoryData category;
  final double total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final share = total <= 0 ? 0.0 : category.amount / total * 100;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: _Card(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: category.color.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(category.icon, color: category.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  '${_operationsCountLabel(category.count)} · ${_percentLabel(share)}',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MoneyText(
            _money(category.amount),
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const Icon(Icons.chevron_right_rounded, color: _muted),
        ]),
      ),
    );
  }
}

/// Spending of one category: total, comparison and its operations.
class CategoryDetailsPage extends StatefulWidget {
  const CategoryDetailsPage({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    required this.transactions,
    required this.period,
    required this.range,
    this.onEditTransaction,
  });

  final String name;
  final IconData icon;
  final Color color;
  final List<MoneyTransaction> transactions;
  final AnalyticsPeriod period;
  final DateRange range;
  final Future<void> Function(MoneyTransaction transaction)? onEditTransaction;

  @override
  State<CategoryDetailsPage> createState() => _CategoryDetailsPageState();
}

class _CategoryDetailsPageState extends State<CategoryDetailsPage> {
  Future<void> _edit(MoneyTransaction transaction) async {
    await widget.onEditTransaction?.call(transaction);
    if (mounted) setState(() {});
  }

  String _comparison(double total, double previous) {
    final english = _appLanguage == AppLanguage.english;
    final previousLabel = previousPeriodLabel(widget.period);
    final change = percentChange(total, previous);
    if (change == null) {
      return english
          ? 'No spending in $previousLabel'
          : 'За $previousLabel трат не было';
    }
    final rounded = change.abs().round();
    if (rounded == 0) {
      return english
          ? 'Same as $previousLabel'
          : 'Столько же, сколько за $previousLabel';
    }
    if (change > 0) {
      return english
          ? '$rounded% more than $previousLabel'
          : 'На $rounded% больше, чем за $previousLabel';
    }
    return english
        ? '$rounded% less than $previousLabel'
        : 'На $rounded% меньше, чем за $previousLabel';
  }

  @override
  Widget build(BuildContext context) {
    final range = widget.range;
    final previousRange = previousAnalyticsRange(widget.period, range);
    final operations = widget.transactions
        .where((item) =>
            item.kind == TransactionKind.expense &&
            item.categoryName == widget.name &&
            range.contains(_dateOf(item)))
        .toList()
      ..sort((left, right) => _dateOf(right).compareTo(_dateOf(left)));
    final total =
        operations.fold<double>(0, (sum, item) => sum + item.amount.abs());
    final previous =
        categorySpent(widget.transactions, widget.name, previousRange);
    final allExpenses = widget.transactions
        .where((item) =>
            item.kind == TransactionKind.expense &&
            range.contains(_dateOf(item)))
        .fold<double>(0, (sum, item) => sum + item.amount.abs());
    final share = allExpenses <= 0 ? 0.0 : total / allExpenses;
    final average = operations.isEmpty ? 0.0 : total / operations.length;
    final change = percentChange(total, previous);
    final rebuy =
        rebuyStats(widget.transactions, category: widget.name, range: range);
    final comparisonColor = change == null || change.abs().round() == 0
        ? _muted
        : change > 0
            ? _coral
            : _mint;

    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(widget.icon, color: widget.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  analyticsPeriodTitle(widget.period, range),
                  style: const TextStyle(color: _muted),
                ),
              ),
              const SizedBox(height: 20),
              _Card(
                padding: const EdgeInsets.all(19),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Потрачено',
                        style: TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 7),
                    MoneyText(
                      _money(total),
                      style: const TextStyle(
                          fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _comparison(total, previous),
                      style: TextStyle(
                          color: comparisonColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                    if (previous > 0) ...[
                      const SizedBox(height: 3),
                      MoneyText(
                        '${_appLanguage == AppLanguage.english ? 'Previous period' : 'Прошлый период'}: ${_money(previous)}',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Операций',
                            style: TextStyle(color: _muted, fontSize: 12)),
                        const SizedBox(height: 7),
                        Text('${operations.length}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 17)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Средний чек',
                            style: TextStyle(color: _muted, fontSize: 12)),
                        const SizedBox(height: 7),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: MoneyText(
                            _money(average),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 17),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              _Card(
                padding: const EdgeInsets.all(17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Expanded(
                        child: Text('Доля от всех расходов',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      Text(
                        _percentLabel(share * 100),
                        style: TextStyle(
                            color: widget.color, fontWeight: FontWeight.w800),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    BudgetBar(
                        value: share.clamp(0, 1).toDouble(),
                        color: widget.color),
                  ],
                ),
              ),
              if (rebuy.rated > 0) ...[
                const SizedBox(height: 12),
                RebuySummaryCard(stats: rebuy),
              ],
              const SizedBox(height: 26),
              const Text(
                'История операций',
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              if (operations.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Center(
                    child: Text('Нет операций за этот период',
                        style: TextStyle(color: _muted)),
                  ),
                )
              else
                ...operations.map((item) => TransactionTile(
                      item: item,
                      onTap: widget.onEditTransaction == null
                          ? null
                          : () => _edit(item),
                    )),
            ],
          ),
        ),
      ),
    );
  }
}
