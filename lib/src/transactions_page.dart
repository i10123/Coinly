part of '../main.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    required this.transactions,
    required this.onAdd,
    required this.onEdit,
    this.categories = const [],
    this.accounts = const [],
  });
  final List<MoneyTransaction> transactions;
  final ValueChanged<TransactionKind> onAdd;
  final ValueChanged<MoneyTransaction> onEdit;
  final List<FinanceCategory> categories;
  final List<BudgetAccount> accounts;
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
    // A renamed or deleted category must not keep filtering by its old name.
    final names = {for (final item in widget.categories) item.name};
    final kept = _filter.categories.where(names.contains).toSet();
    if (kept.length != _filter.categories.length) {
      _filter = _filter.copyWith(categories: kept);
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
    final updated = await showModalBottomSheet<TransactionFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TransactionFilterSheet(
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

  Widget _headerButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool active = false,
    int badge = 0,
  }) =>
      Stack(clipBehavior: Clip.none, children: [
        IconButton(
          tooltip: _tr(tooltip),
          onPressed: onPressed,
          // Keeps the header as tall as the title: the guided tour
          // highlights fixed positions on this screen.
          style: IconButton.styleFrom(
            minimumSize: const Size(38, 28),
            padding: const EdgeInsets.symmetric(horizontal: 7),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: active ? _amber : _ink,
          ),
          icon: Icon(icon, size: 22),
        ),
        if (badge > 0)
          Positioned(
            right: 2,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: _amber,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$badge',
                style: const TextStyle(
                    color: _navy, fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final baseTransactions = filter.allTime
        ? widget.transactions
        : widget.transactions
            .where((item) => _sameMonth(_dateOf(item), selectedMonth))
            .toList();
    final filtered = baseTransactions.where(filter.matches).toList();
    if (filter.allTime) {
      filtered.sort((left, right) => _dateOf(right).compareTo(_dateOf(left)));
    }
    final income = filtered
        .where((item) => item.kind == TransactionKind.income)
        .fold<double>(0, (sum, item) => sum + item.amount.abs());
    final expense = filtered
        .where((item) => item.kind == TransactionKind.expense)
        .fold<double>(0, (sum, item) => sum + item.amount.abs());
    final visibleTransactions = filtered
        .where((item) => selectedType == null || item.kind == selectedType)
        .toList();
    final currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
    final canGoNext = selectedMonth.isBefore(currentMonth);
    final english = _appLanguage == AppLanguage.english;
    final periodLabel = filter.allTime
        ? (english ? 'all time' : 'всё время')
        : _monthTitle(selectedMonth);
    final totalsLabel = filter.isActive
        ? (english
            ? 'Filtered totals · $periodLabel'
            : 'Итоги по фильтру · $periodLabel')
        : 'Итоги за ${_monthTitle(selectedMonth)}';
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Операции',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              _headerButton(
                icon: _searchOpen ? Icons.search_off_rounded : Icons.search,
                tooltip: 'Поиск',
                active: _searchOpen,
                onPressed: _toggleSearch,
              ),
              _headerButton(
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
                prefixIcon: const Icon(Icons.search, color: _muted),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: _tr('Очистить'),
                        onPressed: () => setState(() {
                          _searchController.clear();
                          _filter = _filter.copyWith(query: '');
                        }),
                        icon: const Icon(Icons.close_rounded, color: _muted),
                      ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (filter.allTime)
            SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  english ? 'All time' : 'За всё время',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            )
          else
            Row(children: [
              IconButton(
                  onPressed: () => setState(() => selectedMonth =
                      DateTime(selectedMonth.year, selectedMonth.month - 1)),
                  icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                  child: Text(_monthTitle(selectedMonth),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w800))),
              IconButton(
                  onPressed: canGoNext
                      ? () => setState(() => selectedMonth =
                          DateTime(selectedMonth.year, selectedMonth.month + 1))
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded)),
            ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Text(
                totalsLabel,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (filter.extraFilterCount > 0)
              TextButton(
                onPressed: _resetFilters,
                style: TextButton.styleFrom(
                  foregroundColor: _amber,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Сбросить фильтры'),
              ),
          ]),
          const SizedBox(height: 10),
          _Card(
            child: Row(
              children: [
                Expanded(
                  child: _Total(
                    text: 'Доходы',
                    amount: '+ ${_money(income)}',
                    color: _mint,
                  ),
                ),
                const SizedBox(
                  width: 1,
                  height: 38,
                  child: ColoredBox(color: Color(0xFF343B48)),
                ),
                Expanded(
                  child: _Total(
                    text: 'Расходы',
                    amount: '− ${_money(expense)}',
                    color: _coral,
                  ),
                ),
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
              SelectorOption<TransactionKind?>(
                  TransactionKind.income, 'Доходы'),
              SelectorOption<TransactionKind?>(
                  TransactionKind.transfer, 'Переводы'),
            ],
          ),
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
          if (visibleTransactions.isEmpty && filter.isActive)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child:
                    Text('Ничего не найдено', style: TextStyle(color: _muted)),
              ),
            ),
          ...visibleTransactions.map((item) =>
              TransactionTile(item: item, onTap: () => widget.onEdit(item))),
        ],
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

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child:
              Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Categories still used by old operations stay selectable.
    final categoryNames = {
      for (final category in widget.categories) category.name: category,
    };
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .88,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFF202632),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _muted.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: Text(
                      'Фильтры',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
                const SizedBox(height: 12),
                _label('Период'),
                PillSelector<bool>(
                  value: _allTime,
                  onChanged: (value) => setState(() => _allTime = value),
                  options: const [
                    SelectorOption(false, 'Выбранный месяц'),
                    SelectorOption(true, 'Всё время'),
                  ],
                ),
                const SizedBox(height: 18),
                _label('Категории'),
                ChoiceGrid(
                  items: categoryNames.values
                      .map((item) => SoftChoiceChip(
                            label: item.name,
                            icon: item.icon,
                            color: item.color,
                            selected: _categories.contains(item.name),
                            onTap: () => _toggle(_categories, item.name),
                          ))
                      .toList(),
                ),
                if (widget.accounts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _label('Счета'),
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
                _label('Сумма'),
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
                    child: FilledButton(
                      onPressed: _apply,
                      child: const Text('Применить'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
