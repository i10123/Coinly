part of '../main.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({
    super.key,
    required this.transactions,
    required this.balance,
    required this.accountNames,
    this.categories = const [],
    this.onEditTransaction,
  });

  final List<MoneyTransaction> transactions;
  final double balance;
  final Set<String> accountNames;
  final List<FinanceCategory> categories;
  final Future<void> Function(MoneyTransaction transaction)? onEditTransaction;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late DateTime _selectedMonth;
  DateTime? _selectedWeekEnd;
  var _period = AnalyticsPeriod.month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  Future<void> _openCategory(
      ExpenseCategoryData category, DateRange range) async {
    await _openCategoryDetails(
      context,
      name: category.name,
      icon: category.icon,
      color: category.color,
      transactions: widget.transactions,
      period: _period,
      range: range,
      onEditTransaction: widget.onEditTransaction,
    );
    if (mounted) setState(() {});
  }

  Future<void> _selectPeriod(DateTime now, DateRange range) async {
    var earliest = DateTime(now.year, now.month - 11);
    var latest = now;
    for (final item in widget.transactions) {
      final date = _dateOf(item).toLocal();
      if (date.isBefore(earliest)) earliest = date;
      if (date.isAfter(latest)) latest = date;
    }
    if (_period == AnalyticsPeriod.week) {
      final lastDay = _shiftDay(range.end, -1);
      final selectedDay = await showDatePicker(
        context: context,
        initialDate: lastDay,
        firstDate: earliest.isBefore(lastDay) ? earliest : lastDay,
        lastDate: latest.isAfter(lastDay) ? latest : lastDay,
        helpText: _analyticsText(
          'Выберите последний день недели',
          'Choose the last day of the week',
        ),
      );
      if (selectedDay != null && mounted) {
        setState(() {
          _selectedWeekEnd = _shiftDay(selectedDay, 1);
          _selectedMonth = DateTime(selectedDay.year, selectedDay.month);
        });
      }
      return;
    }
    final step = switch (_period) {
      AnalyticsPeriod.quarter => 3,
      AnalyticsPeriod.year => 12,
      _ => 1,
    };
    final first = analyticsRange(_period, latest, now).start;
    final monthCount =
        (first.year - earliest.year) * 12 + first.month - earliest.month;
    final selection = await _showCoinlySheet<DateTime>(
      context,
      (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: _analyticsText('Выберите период', 'Choose a period'),
            icon: Icons.calendar_month_outlined,
            onClose: () => Navigator.pop(sheetContext),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .55,
            ),
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              itemCount: monthCount ~/ step + 1,
              itemBuilder: (context, index) {
                final month = DateTime(first.year, first.month - index * step);
                final choice = analyticsRange(_period, month, now);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SheetOption(
                    label: Text(analyticsPeriodTitle(_period, choice)),
                    icon: Icons.calendar_today_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    trailing: choice == range
                        ? const Icon(Icons.check_rounded)
                        : const SizedBox.shrink(),
                    onTap: () => Navigator.pop(sheetContext, month),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (selection != null && mounted) {
      setState(() {
        _selectedMonth = selection;
        _selectedWeekEnd = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekEnd = _selectedWeekEnd;
    final range = _period == AnalyticsPeriod.week && weekEnd != null
        ? DateRange(_shiftDay(weekEnd, -7), weekEnd)
        : analyticsRange(_period, _selectedMonth, now);
    final periodTransactions = widget.transactions
        .where((item) => range.contains(_dateOf(item)))
        .toList();
    final totals = _incomeAndExpenses(periodTransactions);
    final categories =
        expenseCategoryTotals(periodTransactions, widget.categories);
    final flowEnd = switch (_period) {
      AnalyticsPeriod.quarter ||
      AnalyticsPeriod.year =>
        range.contains(now) ? now : _shiftDay(range.end, -1),
      _ => _selectedMonth,
    };
    final monthlyData = _monthlyFlow(widget.transactions, flowEnd);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Аналитика',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () => _selectPeriod(now, range),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          analyticsPeriodTitle(_period, range),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PillSelector<AnalyticsPeriod>(
            value: _period,
            onChanged: (value) => setState(() => _period = value),
            options: AnalyticsPeriod.values
                .map((period) => SelectorOption(period, period.label))
                .toList(),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, constraints) {
            final income = _AnalyticsMetric(
              label: 'Доходы',
              amount: totals.income,
              color: _mint,
              icon: Icons.south_west_rounded,
            );
            final expense = _AnalyticsMetric(
              label: 'Расходы',
              amount: totals.expense,
              color: _coral,
              icon: Icons.north_east_rounded,
            );
            final labelSize = MediaQuery.textScalerOf(context).scale(14);
            if ((constraints.maxWidth - 10) / 2 < 28 + labelSize * 6) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [income, const SizedBox(height: 10), expense],
              );
            }
            return Row(children: [
              Expanded(child: income),
              const SizedBox(width: 10),
              Expanded(child: expense),
            ]);
          }),
          const SizedBox(height: 24),
          const _SectionTitle(title: 'Расходы по категориям', action: ''),
          const SizedBox(height: 10),
          _ExpenseBreakdownCard(
            key: ValueKey(range),
            categories: categories,
            total: totals.expense,
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final category in categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CategorySpendingTile(
                  category: category,
                  total: totals.expense,
                  onTap: () => _openCategory(category, range),
                ),
              ),
          ],
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Доходы и расходы по месяцам', action: ''),
          const SizedBox(height: 4),
          Text(
            '${_monthTitle(monthlyData.first.month)} – ${_monthTitle(monthlyData.last.month)}',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          _Card(
            child: MonthlyFlowChart(
              key: ValueKey(monthlyData.last.month),
              data: monthlyData,
            ),
          ),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Динамика баланса', action: ''),
          const SizedBox(height: 4),
          Text(
            _analyticsText(
              'По сохранённым операциям',
              'Based on recorded transactions',
            ),
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          _Card(
            child: BalanceChart(
              key: ValueKey(range),
              transactions: widget.transactions,
              balance: widget.balance,
              accountNames: widget.accountNames,
              range: range,
              today: now,
            ),
          ),
        ],
      ),
    );
  }
}

String _analyticsText(String russian, String english) =>
    _appLanguage == AppLanguage.english ? english : russian;

class _AnalyticsMetric extends StatelessWidget {
  const _AnalyticsMetric({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accentFor(context, color);
    return _SummaryCard(
      accent: accent,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _OptionIcon(icon: icon, color: accent),
          const SizedBox(height: 8),
          Text(label,
              style: theme.textTheme.labelLarge?.copyWith(color: accent)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MoneyText(
              _money(amount),
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class MonthlyFlowChart extends StatefulWidget {
  const MonthlyFlowChart({super.key, required this.data});

  final List<MonthlyFlowData> data;

  @override
  State<MonthlyFlowChart> createState() => _MonthlyFlowChartState();
}

class _MonthlyFlowChartState extends State<MonthlyFlowChart> {
  DateTime? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    if (widget.data.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final incomeColor = _accentFor(context, _mint);
    final expenseColor = _accentFor(context, _coral);
    final selected =
        widget.data.where((item) => item.month == _selectedMonth).firstOrNull ??
            widget.data.last;
    final highest = widget.data.fold<double>(
      0,
      (value, item) => math.max(value, math.max(item.income, item.expense)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _monthTitle(selected.month),
          style:
              theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _FlowAmount(
                label: 'Доходы', amount: selected.income, color: incomeColor),
            _FlowAmount(
                label: 'Расходы',
                amount: selected.expense,
                color: expenseColor),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final item in widget.data)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: item.month == selected.month,
                  label:
                      '${_monthTitle(item.month)}. ${_tr('Доходы')} ${_money(item.income)} $_displayCurrency, ${_tr('Расходы')} ${_money(item.expense)} $_displayCurrency',
                  child: Material(
                    color: item.month == selected.month
                        ? theme.colorScheme.primary.withValues(alpha: .10)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedMonth = item.month),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 96,
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final width =
                                      math.min(12.0, constraints.maxWidth / 4);
                                  return Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _FlowBar(item.income, highest,
                                          incomeColor, width),
                                      const SizedBox(width: 3),
                                      _FlowBar(item.expense, highest,
                                          expenseColor, width),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _monthShort(item.month),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: item.month == selected.month
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FlowAmount extends StatelessWidget {
  const _FlowAmount({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          MoneyText(
            _money(amount),
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      );
}

class _FlowBar extends StatelessWidget {
  const _FlowBar(this.amount, this.highest, this.color, this.width);

  final double amount;
  final double highest;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        duration: _motionDuration(context, _quickMotion),
        curve: _motionCurve,
        tween: Tween(end: highest == 0 ? 0 : amount / highest),
        builder: (context, fraction, bar) => Transform.scale(
          scaleY: fraction,
          alignment: Alignment.bottomCenter,
          child: bar,
        ),
        child: SizedBox(
          width: width,
          height: 96,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ),
      );
}

String _monthShort(DateTime date) {
  const months = [
    'янв',
    'фев',
    'мар',
    'апр',
    'май',
    'июн',
    'июл',
    'авг',
    'сен',
    'окт',
    'ноя',
    'дек',
  ];
  return _tr(months[date.month - 1]);
}

class _ExpenseBreakdownCard extends StatefulWidget {
  const _ExpenseBreakdownCard({
    super.key,
    required this.categories,
    required this.total,
  });

  final List<ExpenseCategoryData> categories;
  final double total;

  @override
  State<_ExpenseBreakdownCard> createState() => _ExpenseBreakdownCardState();
}

class _ExpenseBreakdownCardState extends State<_ExpenseBreakdownCard> {
  String? _selectedName;

  void _select(TapUpDetails details, List<ExpenseCategoryData> categories) {
    final delta = details.localPosition - const Offset(56, 56);
    if (delta.distance < 30 || delta.distance > 56) return;
    final turn = (math.atan2(delta.dy, delta.dx) + math.pi / 2) % (math.pi * 2);
    final amountAtPosition = turn / (math.pi * 2) * widget.total;
    var cumulative = 0.0;
    for (final category in categories) {
      cumulative += category.amount;
      if (amountAtPosition < cumulative) {
        setState(() {
          _selectedName = _selectedName == category.name ? null : category.name;
        });
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.total <= 0) {
      return _Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_analyticsText(
              'За этот период пока нет расходов',
              'No expenses in this period',
            )),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    final positive =
        widget.categories.where((item) => item.amount > 0).toList();
    final selected =
        positive.where((item) => item.name == _selectedName).firstOrNull;
    return _Card(
      child: Row(
        children: [
          SizedBox.square(
            dimension: 112,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _select(details, positive),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter:
                      _DonutPainter(positive, widget.total, selected?.name),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected?.name ??
                      _analyticsText('Всего расходов', 'Total expenses'),
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: MoneyText(
                    _money(selected?.amount ?? widget.total),
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (selected != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _percentLabel(selected.amount / widget.total * 100),
                    style:
                        TextStyle(color: _accentFor(context, selected.color)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.categories, this.total, this.selectedName);

  final List<ExpenseCategoryData> categories;
  final double total;
  final String? selectedName;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: 45);
    final paint = Paint()..style = PaintingStyle.stroke;
    var start = -math.pi / 2;
    for (final category in categories) {
      final sweep = math.pi * 2 * category.amount / total;
      final gap = categories.length == 1 ? 0.0 : math.min(.045, sweep * .15);
      canvas.drawArc(
        rect,
        start + gap / 2,
        sweep - gap,
        false,
        paint
          ..color = category.color
          ..strokeWidth = category.name == selectedName ? 19 : 15,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.categories != categories ||
      oldDelegate.total != total ||
      oldDelegate.selectedName != selectedName;
}

class BalanceChart extends StatelessWidget {
  const BalanceChart({
    super.key,
    required this.transactions,
    required this.balance,
    required this.accountNames,
    required this.range,
    this.today,
  });

  final List<MoneyTransaction> transactions;
  final double balance;
  final Set<String> accountNames;
  final DateRange range;
  final DateTime? today;

  static const _plotHeight = 122.0;

  List<Offset> _offsets(double width, List<_BalanceHistoryPoint> history) {
    final start = history.first.date;
    final duration = _elapsedCalendarDays(start, history.last.date);
    final amounts = history.map((point) => point.balance);
    final min = amounts.reduce(math.min);
    final max = amounts.reduce(math.max);
    final spread = max - min;
    final padding = math.min(8.0, width / 2);
    return [
      for (final point in history)
        Offset(
          padding +
              _elapsedCalendarDays(start, point.date) /
                  duration *
                  (width - padding * 2),
          spread == 0
              ? _plotHeight / 2
              : 12 + (max - point.balance) / spread * (_plotHeight - 24),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tomorrow = _shiftDay((today ?? DateTime.now()).toLocal(), 1);
    final end = range.end.isBefore(tomorrow) ? range.end : tomorrow;
    final hasStarted = range.start.isBefore(end);
    final history = hasStarted
        ? _buildBalanceHistory(
            transactions,
            accountNames,
            balance,
            DateRange(range.start, end),
          )
        : const <_BalanceHistoryPoint>[];
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(hasStarted
              ? _analyticsText(
                  'Добавьте счёт, чтобы увидеть баланс',
                  'Add an account to see your balance',
                )
              : _analyticsText(
                  'Период ещё не начался', 'This period has not started')),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => _BalanceTimeline(
        history: history,
        offsets: _offsets(constraints.maxWidth, history),
        startsOn: range.start,
        height: _plotHeight,
      ),
    );
  }
}

class _BalanceTimeline extends StatefulWidget {
  const _BalanceTimeline({
    required this.history,
    required this.offsets,
    required this.startsOn,
    required this.height,
  });

  final List<_BalanceHistoryPoint> history;
  final List<Offset> offsets;
  final DateTime startsOn;
  final double height;

  @override
  State<_BalanceTimeline> createState() => _BalanceTimelineState();
}

class _BalanceTimelineState extends State<_BalanceTimeline> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant _BalanceTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = _selectedIndex;
    if (selected == null || widget.history == oldWidget.history) return;
    final previous = oldWidget.history[selected].date;
    final index = widget.history.indexWhere((point) => point.date == previous);
    _selectedIndex = index < 0 ? null : index;
  }

  void _selectAt(double x) {
    final offsets = widget.offsets;
    var left = 0;
    var right = offsets.length - 1;
    while (left < right) {
      final middle = (left + right) ~/ 2;
      final boundary = (offsets[middle].dx + offsets[middle + 1].dx) / 2;
      if (x <= boundary) {
        right = middle;
      } else {
        left = middle + 1;
      }
    }
    _selectIndex(left);
  }

  void _selectIndex(int index) {
    if (_selectedIndex != index) setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = _selectedIndex ?? history.length - 1;
    final point = history[index];
    final marker = widget.offsets[index];
    String dateLabel(int position) => position == 0
        ? _analyticsText('На начало периода', 'Opening balance')
        : _shortDate(history[position].date);
    String semanticsValue(int position) =>
        '${dateLabel(position)} · ${_money(history[position].balance)} $_displayCurrency';
    final previous = index > 0 ? index - 1 : null;
    final next = index < history.length - 1 ? index + 1 : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel(index),
          style: theme.textTheme.labelLarge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(
            _money(point.balance),
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: Semantics(
            label: _tr('Динамика баланса'),
            value: semanticsValue(index),
            decreasedValue: previous == null ? null : semanticsValue(previous),
            increasedValue: next == null ? null : semanticsValue(next),
            onDecrease: previous == null ? null : () => _selectIndex(previous),
            onIncrease: next == null ? null : () => _selectIndex(next),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _selectAt(details.localPosition.dx),
              onHorizontalDragUpdate: (details) =>
                  _selectAt(details.localPosition.dx),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _LinePainter(
                        widget.offsets,
                        colors.primary,
                        colors.outlineVariant,
                      ),
                    ),
                  ),
                  Positioned(
                    left: marker.dx - 8,
                    top: marker.dy - 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: .18),
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: SizedBox.square(
                          dimension: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                _shortDate(widget.startsOn),
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
            Text(
              _shortDate(history.last.date),
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.points, this.color, this.gridColor);

  final List<Offset> points;
  final Color color;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = gridColor.withValues(alpha: .5);
    for (final fraction in const [.15, .5, .85]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(8, y), Offset(size.width - 8, y), grid);
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var index = 1; index < points.length; index++) {
      final previous = points[index - 1];
      final point = points[index];
      path.lineTo(point.dx, previous.dy);
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor;
}
