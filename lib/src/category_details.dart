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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final share = total <= 0 ? 0.0 : category.amount / total * 100;
    return Material(
      color: colors.surface,
      shape: _panelShape(context),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            _OptionIcon(icon: category.icon, color: category.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  material.Text(_categoryLabel(category.name, category.icon),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    '${_operationsCountLabel(category.count)} · ${_percentLabel(share)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: MoneyText(
                  _money(category.amount),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            _CoinlyIcon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ]),
        ),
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

  String _comparison(double? change) {
    final english = _appLanguage == AppLanguage.english;
    final previousLabel = previousPeriodLabel(widget.period);
    if (change == null) {
      return english
          ? 'No spending in $previousLabel'
          : 'За $previousLabel трат не было';
    }
    if (change == 0) {
      return english
          ? 'Same as $previousLabel'
          : 'Столько же, сколько за $previousLabel';
    }
    final percentage = _percentLabel(change.abs());
    if (change > 0) {
      return english
          ? '$percentage more than $previousLabel'
          : 'На $percentage больше, чем за $previousLabel';
    }
    return english
        ? '$percentage less than $previousLabel'
        : 'На $percentage меньше, чем за $previousLabel';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurfaceVariant;
    final accent = _accentFor(context, widget.color);
    final range = widget.range;
    final previousRange = previousAnalyticsRange(widget.period, range);
    final operations = _transactionsNewestFirst(
      widget.transactions.where((item) =>
          item.kind == TransactionKind.expense &&
          item.categoryName == widget.name &&
          range.contains(_dateOf(item))),
    );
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
    final comparisonColor = change == null || change == 0
        ? muted
        : _accentFor(context, change > 0 ? _coral : _mint);

    return Scaffold(
      appBar: AppBar(
        title: material.Text(_categoryLabel(widget.name, widget.icon),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: theme.scaffoldBackgroundColor,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: PageFrame(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  analyticsPeriodTitle(widget.period, range),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
              const SizedBox(height: 10),
              _SummaryCard(
                accent: accent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Потрачено',
                                style: theme.textTheme.labelLarge
                                    ?.copyWith(color: accent)),
                            const SizedBox(height: 5),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: MoneyText(
                                _money(total),
                                style: theme.textTheme.headlineLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _OptionIcon(icon: widget.icon, color: accent),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      _comparison(change),
                      style: TextStyle(
                          color: comparisonColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                    if (previous > 0) ...[
                      const SizedBox(height: 3),
                      MoneyText(
                        '${_appLanguage == AppLanguage.english ? 'Previous period' : 'Прошлый период'}: ${_money(previous)}',
                        style: TextStyle(color: muted, fontSize: 12),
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
                        Text('Операций',
                            style: TextStyle(color: muted, fontSize: 12)),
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
                        Text('Средний чек',
                            style: TextStyle(color: muted, fontSize: 12)),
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
                            color: accent, fontWeight: FontWeight.w800),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    BudgetBar(
                        value: share.clamp(0, 1).toDouble(), color: accent),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              const _SectionTitle(title: 'История операций', action: ''),
              const SizedBox(height: 10),
              if (operations.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Center(
                    child: Text('Нет операций за этот период',
                        style: TextStyle(color: muted)),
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
