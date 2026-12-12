part of '../main.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage(
      {super.key,
      required this.accounts,
      required this.cards,
      required this.onAdd,
      required this.onEdit,
      required this.onAddCard,
      required this.onEditCard,
      required this.onDeleteCard,
      required this.onCopyCardNumber});
  final List<BudgetAccount> accounts;
  final List<CardDetails> cards;
  final VoidCallback onAdd;
  final ValueChanged<BudgetAccount> onEdit;
  final VoidCallback onAddCard;
  final ValueChanged<CardDetails> onEditCard;
  final ValueChanged<CardDetails> onDeleteCard;
  final ValueChanged<CardDetails> onCopyCardNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final balance =
        accounts.fold<double>(0, (total, account) => total + account.balance);
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageTitle('Счета'),
          const SizedBox(height: 16),
          _SummaryCard(
            accent: accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Total(
                          text: 'Общий баланс',
                          amount: _money(balance),
                          color: accent,
                          prominent: true),
                    ),
                    const SizedBox(width: 12),
                    _OptionIcon(
                        icon: Icons.account_balance_wallet_outlined,
                        color: accent,
                        size: 52),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onAdd,
                  icon: const _CoinlyIcon(Icons.add_rounded),
                  label: const Text('Добавить счёт'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (accounts.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final nameHeight = _accountNameHeight(
                  context,
                  accounts,
                  _accountListNameStyle(context),
                  constraints.maxWidth - 102,
                );
                return Column(
                  children: [
                    for (final account in accounts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AccountCard(
                          account: account,
                          nameHeight: nameHeight,
                          onTap: () => onEdit(account),
                        ),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Реквизиты карт', action: ''),
          const SizedBox(height: 10),
          for (final card in cards)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CardDetailsTile(
                card: card,
                onEdit: () => onEditCard(card),
                onDelete: () => onDeleteCard(card),
                onCopyNumber: () => onCopyCardNumber(card),
              ),
            ),
          OutlinedButton.icon(
            onPressed: onAddCard,
            icon: const _CoinlyIcon(Icons.add_rounded),
            label: const Text('Добавить реквизиты карты'),
          ),
        ],
      ),
    );
  }
}

TextStyle _accountListNameStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .titleMedium!
    .copyWith(fontWeight: FontWeight.w800);

double _accountNameHeight(
  BuildContext context,
  Iterable<BudgetAccount> accounts,
  TextStyle style,
  double width,
) {
  final textStyle = DefaultTextStyle.of(context).style.merge(style);
  final painter = TextPainter(
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
  );
  var height = 0.0;
  for (final account in accounts) {
    painter.text = TextSpan(text: account.name, style: textStyle);
    painter.layout(maxWidth: math.max(1, width));
    height = math.max(height, painter.height);
  }
  painter.dispose();
  return height.ceilToDouble();
}

class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.account,
    required this.onTap,
    this.nameHeight = 0,
  });
  final BudgetAccount account;
  final VoidCallback onTap;
  final double nameHeight;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final amountStyle = theme.textTheme.titleMedium!.copyWith(
      color: _accentFor(context, account.color),
      fontWeight: FontWeight.w800,
    );
    final amountHeight =
        MediaQuery.textScalerOf(context).scale(amountStyle.fontSize!) *
                (amountStyle.height ?? 1.5) +
            2;
    return Material(
      color: colors.surface,
      shape: _panelShape(context),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            _OptionIcon(icon: account.icon, color: account.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: nameHeight),
                    child: material.Text(account.name,
                        style: _accountListNameStyle(context)),
                  ),
                  const SizedBox(height: 3),
                  Text(account.type,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 3),
                  SizedBox(
                    width: double.infinity,
                    height: amountHeight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: MoneyText(_money(account.balance),
                          style: amountStyle),
                    ),
                  ),
                ],
              ),
            ),
            _CoinlyIcon(Icons.chevron_right_rounded,
                size: 24, color: colors.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

class CardDetailsTile extends StatelessWidget {
  const CardDetailsTile(
      {super.key,
      required this.card,
      required this.onEdit,
      required this.onDelete,
      required this.onCopyNumber});
  final CardDetails card;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCopyNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _Cover(
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const _CoinlyIcon(Icons.credit_card_rounded, color: _iris),
            const Spacer(),
            IconButton(
              tooltip: _tr('Копировать номер карты'),
              onPressed: onCopyNumber,
              icon: const _CoinlyIcon(Icons.copy_outlined, size: 20, color: _ink),
            ),
            PopupMenuButton<VoidCallback>(
              icon: const _CoinlyIcon(Icons.more_horiz_rounded, size: 22, color: _ink),
              tooltip: _tr('Действия с картой'),
              position: PopupMenuPosition.under,
              color: colors.surface,
              surfaceTintColor: Colors.transparent,
              shape: _panelShape(context, radius: 16),
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: onEdit,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _OptionIcon(
                        icon: Icons.edit_outlined, color: colors.primary),
                    title: const Text('Редактировать'),
                  ),
                ),
                PopupMenuItem(
                  value: onDelete,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _OptionIcon(
                        icon: Icons.delete_outline_rounded,
                        color: colors.error),
                    title:
                        Text('Удалить', style: TextStyle(color: colors.error)),
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 8),
          material.Text(card.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(color: _ink)),
          const SizedBox(height: 3),
          material.Text(
            '${card.bank} · ${_currencySymbol(card.currency)}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: const Color(0xFFDCE0FA)),
          ),
          const SizedBox(height: 14),
          material.Text(
            '••••  ${card.lastFour}',
            style: theme.textTheme.titleMedium?.copyWith(
              color: _ink,
              letterSpacing: 2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class CardDetailsFormSheet extends StatefulWidget {
  const CardDetailsFormSheet({super.key, this.card});
  final CardDetails? card;
  @override
  State<CardDetailsFormSheet> createState() => _CardDetailsFormSheetState();
}

class _CardDetailsFormSheetState extends State<CardDetailsFormSheet> {
  late final TextEditingController title;
  late final TextEditingController bank;
  late final TextEditingController number;
  late final TextEditingController expiry;
  late String currency;
  String? _validationError;
  @override
  void initState() {
    super.initState();
    final card = widget.card;
    title = TextEditingController(text: card?.title ?? '');
    bank = TextEditingController(text: card?.bank ?? '');
    number = TextEditingController(text: card?.number ?? '');
    expiry = TextEditingController(text: card?.expiry ?? '');
    currency = card?.currency ?? 'BYN';
  }

  @override
  void dispose() {
    title.dispose();
    bank.dispose();
    number.dispose();
    expiry.dispose();
    super.dispose();
  }

  void _clearValidationError(String _) {
    if (_validationError != null) setState(() => _validationError = null);
  }

  void _save() {
    final enteredNumber = number.text.trim();
    final enteredExpiry = expiry.text.trim();
    final storedNumber = widget.card?.number;
    // Older versions saved only the last four digits.
    final keptLegacyNumber = storedNumber != null &&
        enteredNumber == storedNumber &&
        RegExp(r'^\d{0,4}$').hasMatch(storedNumber);
    final error = title.text.trim().isEmpty
        ? 'Введите название карты'
        : bank.text.trim().isEmpty
            ? 'Введите название банка'
            : !keptLegacyNumber &&
                    !RegExp(r'^\d{12,19}$').hasMatch(enteredNumber)
                ? 'Введите полный номер карты'
                : enteredExpiry.isNotEmpty &&
                        enteredExpiry != widget.card?.expiry &&
                        !RegExp(r'^(0[1-9]|1[0-2])/\d{2}$')
                            .hasMatch(enteredExpiry)
                    ? 'Введите срок в формате ММ/ГГ'
                    : null;
    if (error != null) {
      setState(() => _validationError = error);
      return;
    }
    Navigator.pop(
      context,
      CardDetails(
        title.text.trim(),
        bank.text.trim(),
        currency,
        enteredNumber,
        enteredExpiry,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title:
                widget.card == null ? 'Реквизиты карты' : 'Редактировать карту',
            icon: Icons.credit_card_rounded,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 16),
          _SheetValidationMessage(_validationError),
          TextField(
              controller: title,
              onChanged: _clearValidationError,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: _tr('Название карты'))),
          const SizedBox(height: 10),
          TextField(
              controller: bank,
              onChanged: _clearValidationError,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: _tr('Банк'))),
          const SizedBox(height: 10),
          _BottomSheetSelectField(
            label: 'Валюта',
            value: currency,
            options: const ['BYN', 'RUB', 'USD', 'EUR'],
            onChanged: (value) => setState(() => currency = value),
          ),
          const SizedBox(height: 10),
          TextField(
              controller: number,
              onChanged: _clearValidationError,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              enableSuggestions: false,
              autocorrect: false,
              enableIMEPersonalizedLearning: false,
              maxLength: 19,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                  labelText: _tr('Номер карты'),
                  hintText: _appLanguage == AppLanguage.english
                      ? '12–19 digits'
                      : '12–19 цифр',
                  counterText: '')),
          const SizedBox(height: 10),
          TextField(
              controller: expiry,
              onChanged: _clearValidationError,
              keyboardType: TextInputType.datetime,
              textInputAction: TextInputAction.done,
              maxLength: 5,
              inputFormatters: const [_ExpiryDateInputFormatter()],
              decoration: InputDecoration(
                  labelText: _tr('Срок действия'),
                  hintText: 'MM/YY',
                  counterText: '')),
          const SizedBox(height: 22),
          _SheetPrimaryButton(label: 'Сохранить', onPressed: _save),
        ],
      );
}

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({
    super.key,
    required this.categories,
    required this.onChanged,
    required this.onRenamed,
    this.transactions = const [],
    this.onEditTransaction,
  });
  final List<FinanceCategory> categories;
  final VoidCallback onChanged;
  final List<MoneyTransaction> transactions;
  final Future<void> Function(MoneyTransaction transaction)? onEditTransaction;

  /// Called before [onChanged] so operations follow the renamed category.
  final void Function(String previousName, String updatedName) onRenamed;
  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  Future<void> _edit(FinanceCategory? category) async {
    final name = await _showCategoryNameSheet(
      context,
      category?.name,
      widget.categories
          .where((item) => item != category)
          .map((item) => item.name),
    );
    if (!mounted || name == null || name == category?.name) return;
    final previousName = category?.name;
    setState(() {
      if (category == null) {
        widget.categories.add(FinanceCategory(name, Icons.sell_rounded, _iris));
      } else {
        category.name = name;
      }
    });
    if (previousName != null) widget.onRenamed(previousName, name);
    widget.onChanged();
  }

  Future<void> _delete(FinanceCategory category) async {
    final confirmed = await _confirmCoinlyAction(
      context,
      title: 'Удалить категорию?',
      description:
          'Существующие операции сохранят эту категорию. Для связанных шаблонов нужно будет выбрать другую.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (!mounted || confirmed != true || widget.categories.length < 2) return;
    setState(() => widget.categories.remove(category));
    widget.onChanged();
  }

  Future<void> _open(FinanceCategory category, DateRange range) async {
    await _openCategoryDetails(
      context,
      name: category.name,
      icon: category.icon,
      color: category.color,
      transactions: widget.transactions,
      period: AnalyticsPeriod.month,
      range: range,
      onEditTransaction: widget.onEditTransaction,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final range = analyticsRange(AnalyticsPeriod.month, DateTime.now());
    final totals = {
      for (final item in expenseCategoryTotals(
          widget.transactions.where((item) => range.contains(_dateOf(item)))))
        item.name: item,
    };
    final monthTotal =
        totals.values.fold<double>(0, (sum, item) => sum + item.amount);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = _accentFor(context, _coral);
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageTitle('Категории'),
          const SizedBox(height: 16),
          _SummaryCard(
            accent: accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Total(
                        text: '${_tr('Расходы')} · ${_monthTitle(range.start)}',
                        amount: _money(monthTotal),
                        color: accent,
                        prominent: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    _OptionIcon(
                        icon: Icons.sell_outlined, color: accent, size: 52),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => _edit(null),
                  icon: const _CoinlyIcon(Icons.add_rounded),
                  label: const Text('Добавить категорию'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final category in widget.categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: colors.surface,
                shape: _panelShape(context),
                clipBehavior: Clip.antiAlias,
                child: Row(children: [
                  Expanded(
                    child: ListTile(
                      onTap: () => _open(category, range),
                      contentPadding: const EdgeInsets.only(left: 14, right: 4),
                      leading: _OptionIcon(
                          icon: category.icon, color: category.color),
                      title: material.Text(
                          _categoryLabel(category.name, category.icon),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          )),
                      subtitle:
                          _categorySpending(context, totals[category.name]),
                    ),
                  ),
                  IconButton(
                    tooltip: _tr('Редактировать'),
                    onPressed: () => _edit(category),
                    icon: const _CoinlyIcon(Icons.edit_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: _tr('Удалить'),
                    onPressed: widget.categories.length == 1
                        ? null
                        : () => _delete(category),
                    icon: const _CoinlyIcon(Icons.delete_outline_rounded, size: 20),
                    color: colors.error,
                  ),
                  const SizedBox(width: 4),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _categorySpending(BuildContext context, ExpenseCategoryData? spent) {
    final theme = Theme.of(context);
    final detailStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (spent == null) {
      return Text(
        _appLanguage == AppLanguage.english
            ? 'No expenses this month'
            : 'В этом месяце трат нет',
        style: detailStyle,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(_money(spent.amount),
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ),
        Text(_operationsCountLabel(spent.count), style: detailStyle),
      ],
    );
  }
}

class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.value, required this.color});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: 8,
          color: color,
          backgroundColor: color.withValues(alpha: .14),
        ),
      );
}
