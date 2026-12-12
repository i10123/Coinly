part of '../main.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    required this.transactions,
    required this.onEdit,
    this.categories = const [],
    this.accounts = const [],
    this.tourTransactionKey,
  });
  final List<MoneyTransaction> transactions;
  final ValueChanged<MoneyTransaction> onEdit;
  final List<FinanceCategory> categories;
  final List<BudgetAccount> accounts;
  final GlobalKey? tourTransactionKey;
  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  TransactionKind? selectedType;
  var _filter = const TransactionFilter();
  var _searchOpen = false;
  final _searchController = TextEditingController();

  @override
  void didUpdateWidget(covariant TransactionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final categories = {for (final item in widget.categories) item.name};
    final accounts = {for (final item in widget.accounts) item.name};
    final keptCategories =
        _filter.categories.where(categories.contains).toSet();
    final keptAccounts = _filter.accounts.where(accounts.contains).toSet();
    if (keptCategories.length != _filter.categories.length ||
        keptAccounts.length != _filter.accounts.length) {
      _filter = _filter.copyWith(
        categories: keptCategories,
        accounts: keptAccounts,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchController.clear();
        _filter = _filter.copyWith(query: '');
      }
    });
  }

  Future<void> _openFilters() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final updated = await _showCoinlySheet<TransactionFilter>(
      context,
      (_) => TransactionFilterSheet(
        filter: _filter,
        categories: widget.categories,
        accounts: widget.accounts,
      ),
    );
    if (updated != null && mounted) setState(() => _filter = updated);
  }

  void _resetFilters() => setState(() => _filter = TransactionFilter(
        query: _filter.query,
      ));

  Widget _headerButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool active = false,
    int badge = 0,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: _tr(tooltip),
          onPressed: onPressed,
          isSelected: active,
          style: IconButton.styleFrom(
            foregroundColor: active ? colors.primary : colors.onSurfaceVariant,
            backgroundColor: active ? colors.primaryContainer : colors.surface,
          ),
          icon: _CoinlyIcon(icon, size: 22),
        ),
        if (badge > 0)
          Positioned(
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$badge',
                  style: TextStyle(
                      color: colors.onPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final filter = _filter;
    final month = analyticsRange(AnalyticsPeriod.month, selectedMonth);
    final filtered = _transactionsNewestFirst(widget.transactions.where(
      (item) =>
          (filter.allTime || month.contains(_dateOf(item))) &&
          filter.matches(item),
    ));
    final today = DateTime.now();
    final nextMonth = DateTime(selectedMonth.year, selectedMonth.month + 1);
    var canGoNext = !today.isBefore(nextMonth);
    if (!filter.allTime && !canGoNext) {
      canGoNext =
          widget.transactions.any((item) => !_dateOf(item).isBefore(nextMonth));
    }
    final (:income, :expense) = _incomeAndExpenses(filtered);
    final visibleTransactions = filtered
        .where((item) => selectedType == null || item.kind == selectedType)
        .toList();
    final english = _appLanguage == AppLanguage.english;
    final periodLabel = filter.allTime
        ? (english ? 'All time' : 'Всё время')
        : _monthTitle(selectedMonth);
    final totalsLabel = english
        ? 'Filtered totals · $periodLabel'
        : 'Итоги по фильтру · $periodLabel';
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: _PageTitle('Операции')),
            _headerButton(
              context,
              icon: _searchOpen ? Icons.search_off_rounded : Icons.search,
              tooltip: 'Поиск',
              active: _searchOpen,
              onPressed: _toggleSearch,
            ),
            const SizedBox(width: 6),
            _headerButton(
              context,
              icon: Icons.tune_rounded,
              tooltip: 'Фильтры',
              active: filter.extraFilterCount > 0,
              badge: filter.extraFilterCount,
              onPressed: _openFilters,
            ),
          ],
        ),
        if (_searchOpen) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (value) =>
                setState(() => _filter = _filter.copyWith(query: value)),
            decoration: InputDecoration(
              hintText: _tr('Название, категория, счёт или сумма'),
              prefixIcon: const _CoinlyIcon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: _tr('Очистить'),
                      onPressed: () => setState(() {
                        _searchController.clear();
                        _filter = _filter.copyWith(query: '');
                      }),
                      icon: const _CoinlyIcon(Icons.close_rounded),
                    ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _SummaryCard(
          accent: colors.primary,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!filter.allTime)
                Row(children: [
                  IconButton(
                    tooltip: _tr('Предыдущий месяц'),
                    onPressed: () => setState(() => selectedMonth =
                        DateTime(selectedMonth.year, selectedMonth.month - 1)),
                    icon: const _CoinlyIcon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      _monthTitle(selectedMonth),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: _tr('Следующий месяц'),
                    onPressed: canGoNext
                        ? () => setState(() => selectedMonth = nextMonth)
                        : null,
                    icon: const _CoinlyIcon(Icons.chevron_right_rounded),
                  ),
                ]),
              if (filter.isActive)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    totalsLabel,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: 8),
              _Card(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(
                    child: _Total(
                      text: 'Доходы',
                      amount: '+ ${_money(income)}',
                      color: _mint,
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: VerticalDivider(color: colors.outlineVariant),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Total(
                      text: 'Расходы',
                      amount: '− ${_money(expense)}',
                      color: _coral,
                    ),
                  ),
                ]),
              ),
              if (filter.extraFilterCount > 0) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _resetFilters,
                    child: const Text('Сбросить фильтры'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        PillSelector<TransactionKind?>(
          value: selectedType,
          onChanged: (value) => setState(() => selectedType = value),
          options: const [
            SelectorOption<TransactionKind?>(null, 'Все'),
            SelectorOption<TransactionKind?>(
                TransactionKind.expense, 'Расходы'),
            SelectorOption<TransactionKind?>(TransactionKind.income, 'Доходы'),
            SelectorOption<TransactionKind?>(
                TransactionKind.transfer, 'Переводы'),
          ],
        ),
        const SizedBox(height: 26),
        const _SectionTitle(title: 'История операций', action: ''),
        const SizedBox(height: 8),
        if (visibleTransactions.isEmpty)
          _Card(
            child: Row(children: [
              _OptionIcon(
                  icon: Icons.receipt_long_rounded, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  filter.isActive
                      ? 'Ничего не найдено'
                      : 'Нет операций за этот период',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
            ]),
          ),
        if (visibleTransactions.isNotEmpty)
          _Card(
            padding: EdgeInsets.zero,
            child: TransactionTile(
              key: widget.tourTransactionKey,
              item: visibleTransactions.first,
              onTap: () => widget.onEdit(visibleTransactions.first),
            ),
          ),
      ],
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: math.max(1, visibleTransactions.length),
        itemBuilder: (context, index) {
          if (index == 0) return header;
          final item = visibleTransactions[index];
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _Card(
              padding: EdgeInsets.zero,
              child:
                  TransactionTile(item: item, onTap: () => widget.onEdit(item)),
            ),
          );
        },
      ),
    );
  }
}

/// Bottom sheet with history filters: period, categories, accounts, amount.
class TransactionFilterSheet extends StatefulWidget {
  const TransactionFilterSheet({
    super.key,
    required this.filter,
    required this.categories,
    required this.accounts,
  });

  final TransactionFilter filter;
  final List<FinanceCategory> categories;
  final List<BudgetAccount> accounts;

  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  late bool _allTime;
  late Set<String> _categories;
  late Set<String> _accounts;
  final _minAmount = TextEditingController();
  final _maxAmount = TextEditingController();

  @override
  void initState() {
    super.initState();
    final filter = widget.filter;
    _allTime = filter.allTime;
    _categories = {...filter.categories};
    _accounts = {...filter.accounts};
    String format(double? value) =>
        value == null ? '' : value.toStringAsFixed(2).replaceAll('.', ',');
    _minAmount.text = format(filter.minAmount);
    _maxAmount.text = format(filter.maxAmount);
  }

  @override
  void dispose() {
    _minAmount.dispose();
    _maxAmount.dispose();
    super.dispose();
  }

  void _toggle(Set<String> values, String value) => setState(() {
        if (!values.remove(value)) values.add(value);
      });

  void _apply() {
    var minAmount = _parseAmount(_minAmount.text);
    var maxAmount = _parseAmount(_maxAmount.text);
    if (minAmount != null && maxAmount != null && minAmount > maxAmount) {
      final swap = minAmount;
      minAmount = maxAmount;
      maxAmount = swap;
    }
    Navigator.pop(
      context,
      TransactionFilter(
        query: widget.filter.query,
        categories: _categories,
        accounts: _accounts,
        minAmount: minAmount,
        maxAmount: maxAmount,
        allTime: _allTime,
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: 'Фильтры',
            icon: Icons.tune_rounded,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 12),
          _label(context, 'Период'),
          PillSelector<bool>(
            value: _allTime,
            onChanged: (value) => setState(() => _allTime = value),
            options: const [
              SelectorOption(false, 'Выбранный месяц'),
              SelectorOption(true, 'Всё время'),
            ],
          ),
          const SizedBox(height: 18),
          _label(context, 'Категории'),
          ChoiceGrid(
            items: widget.categories
                .map((item) => SoftChoiceChip(
                      label: _categoryLabel(item.name, item.icon),
                      icon: item.icon,
                      color: item.color,
                      selected: _categories.contains(item.name),
                      onTap: () => _toggle(_categories, item.name),
                    ))
                .toList(),
          ),
          if (widget.accounts.isNotEmpty) ...[
            const SizedBox(height: 18),
            _label(context, 'Счета'),
            ChoiceGrid(
              items: widget.accounts
                  .map((item) => SoftChoiceChip(
                        label: item.name,
                        icon: item.icon,
                        color: item.color,
                        selected: _accounts.contains(item.name),
                        onTap: () => _toggle(_accounts, item.name),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 18),
          _label(context, 'Сумма'),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _minAmount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_moneyInputFormatter],
                decoration: InputDecoration(labelText: _tr('от')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _maxAmount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_moneyInputFormatter],
                decoration: InputDecoration(labelText: _tr('до')),
              ),
            ),
          ]),
          const SizedBox(height: 23),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(
                  context,
                  TransactionFilter(query: widget.filter.query),
                ),
                child: const Text('Сбросить'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SheetPrimaryButton(label: 'Применить', onPressed: _apply),
            ),
          ]),
        ],
      );
}
