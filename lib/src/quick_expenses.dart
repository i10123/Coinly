part of '../main.dart';

class QuickExpense {
  const QuickExpense(this.name, this.amount, this.account, this.category);

  final String name;
  final double amount;
  final String? account;
  final String category;

  Map<String, dynamic> toJson() => {
        'name': name,
        'amount': amount,
        'account': account,
        'category': category,
      };

  static QuickExpense? tryFromJson(Map<String, dynamic> json) {
    final name = _nonEmptyString(json['name']);
    final category = _nonEmptyString(json['category']);
    final amount = json['amount'];
    if (name == null ||
        category == null ||
        amount is! num ||
        !amount.isFinite ||
        amount <= 0 ||
        amount >= 1000000000000) {
      return null;
    }
    return QuickExpense(
        name, amount.toDouble(), _nonEmptyString(json['account']), category);
  }
}

enum _QuickExpenseAction { edit, delete }

class _QuickExpenseStrip extends StatelessWidget {
  const _QuickExpenseStrip({
    required this.templates,
    required this.categories,
    required this.onAdd,
    required this.onTap,
  });

  final List<QuickExpense> templates;
  final List<FinanceCategory> categories;
  final VoidCallback onAdd;
  final ValueChanged<QuickExpense> onTap;

  @override
  Widget build(BuildContext context) {
    final byName = {for (final category in categories) category.name: category};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: _SectionTitle(title: 'Шаблоны', action: '')),
            if (templates.isNotEmpty)
              IconButton(
                tooltip: _tr('Добавить шаблон'),
                onPressed: onAdd,
                icon: const _CoinlyIcon(Icons.add_circle_outline_rounded),
              ),
          ],
        ),
        if (templates.isEmpty)
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const _CoinlyIcon(Icons.add_rounded),
            label: const Text('Добавить шаблон'),
          )
        else
          SizedBox(
            height: 78 +
                math.max(0.0, MediaQuery.textScalerOf(context).scale(16) - 16) *
                    3,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemExtent: 196,
              itemCount: templates.length,
              itemBuilder: (context, index) {
                final template = templates[index];
                final category = byName[template.category];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _SheetOption(
                    label: material.Text(template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    detail: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: MoneyText(_money(template.amount)),
                    ),
                    icon: category?.icon ?? Icons.bolt_rounded,
                    color: category?.color ?? _iris,
                    trailing: const _CoinlyIcon(Icons.chevron_right_rounded, size: 16),
                    onTap: () => onTap(template),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _QuickExpenseForm extends StatefulWidget {
  const _QuickExpenseForm({
    required this.template,
    required this.confirming,
    required this.accounts,
    required this.categories,
  });

  final QuickExpense? template;
  final bool confirming;
  final List<BudgetAccount> accounts;
  final List<FinanceCategory> categories;

  @override
  State<_QuickExpenseForm> createState() => _QuickExpenseFormState();
}

class _QuickExpenseFormState extends State<_QuickExpenseForm> {
  late final _name = TextEditingController(text: widget.template?.name);
  late final _amount = TextEditingController(
    text: widget.template?.amount.toStringAsFixed(2).replaceAll('.', ','),
  );
  late BudgetAccount? _account;
  late FinanceCategory? _category;
  String? _error;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    _account = template == null && widget.accounts.length == 1
        ? widget.accounts.single
        : widget.accounts
            .where((item) => item.name == template?.account)
            .firstOrNull;
    _category = widget.categories
        .where((item) => item.name == template?.category)
        .firstOrNull;
    if (template != null && _category == null) {
      _error = 'Категория шаблона удалена. Выберите другую.';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final value = _parseAmount(_amount.text);
    if (name.isEmpty) {
      setState(() => _error = 'Введите название');
    } else if (value == null || !value.isFinite || value <= 0) {
      setState(() => _error = 'Введите сумму операции');
    } else if (_account == null) {
      setState(() => _error = 'Выберите счёт');
    } else if (_category == null) {
      setState(() => _error = 'Выберите категорию');
    } else {
      Navigator.pop(
          context, QuickExpense(name, value, _account!.name, _category!.name));
    }
  }

  Future<void> _selectAccount() async {
    if (widget.accounts.isEmpty) {
      setState(() => _error = 'Сначала создайте счёт');
      return;
    }
    final selected =
        await _pickCoinlyAccount(context, widget.accounts, _account);
    if (mounted && selected != null) setState(() => _account = selected);
  }

  Future<void> _selectCategory() async {
    FocusScope.of(context).unfocus();
    final selected = await _showCoinlySheet<FinanceCategory>(
        context,
        (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHeading(
                  title: 'Выберите категорию',
                  icon: Icons.sell_outlined,
                  onClose: () => Navigator.pop(context),
                ),
                const SizedBox(height: 16),
                for (final category in widget.categories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _SheetOption(
                      label: material.Text(
                          _categoryLabel(category.name, category.icon)),
                      icon: category.icon,
                      color: category.color,
                      trailing: category == _category
                          ? _CoinlyIcon(Icons.check_circle_rounded,
                              color: Theme.of(context).colorScheme.primary)
                          : const SizedBox.shrink(),
                      onTap: () => Navigator.pop(context, category),
                    ),
                  ),
              ],
            ));
    if (mounted && selected != null) {
      setState(() {
        _category = selected;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirming = widget.confirming;
    final theme = Theme.of(context);
    final category = _category;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (confirming) ...[
              _OptionIcon(icon: _category!.icon, color: _category!.color),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: confirming
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        material.Text(widget.template!.name,
                            style: theme.textTheme.titleLarge),
                        material.Text(
                          _categoryLabel(category!.name, category.icon),
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    )
                  : _SheetHeading(
                      title: widget.template == null
                          ? 'Новый шаблон расхода'
                          : 'Редактировать шаблон',
                      icon: Icons.bolt_rounded,
                    ),
            ),
            if (widget.template != null)
              IconButton(
                tooltip:
                    _tr(confirming ? 'Редактировать шаблон' : 'Удалить шаблон'),
                icon: _CoinlyIcon(
                  confirming
                      ? Icons.edit_outlined
                      : Icons.delete_outline_rounded,
                  color: confirming ? null : theme.colorScheme.error,
                ),
                onPressed: () => Navigator.pop(
                    context,
                    confirming
                        ? _QuickExpenseAction.edit
                        : _QuickExpenseAction.delete),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (!confirming) ...[
          TextField(
            controller: _name,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration:
                InputDecoration(labelText: _tr('Название'), counterText: ''),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_moneyInputFormatter],
          style: confirming
              ? theme.textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800)
              : null,
          decoration: InputDecoration(
            labelText: _tr('Сумма'),
            suffixIcon: const _CurrencyInputSuffix(),
          ),
        ),
        const SizedBox(height: 12),
        _SheetOption(
          label: _account == null
              ? const Text('Выберите счёт')
              : material.Text(_account!.name),
          detail: const Text('Списать со счёта'),
          icon: _account?.icon ?? Icons.account_balance_wallet_outlined,
          color: _account?.color ?? _iris,
          onTap: _selectAccount,
        ),
        if (!confirming) ...[
          const SizedBox(height: 8),
          _SheetOption(
            label: category == null
                ? const Text('Выберите категорию')
                : material.Text(_categoryLabel(category.name, category.icon)),
            detail: const Text('Категория'),
            icon: _category?.icon ?? Icons.sell_outlined,
            color: _category?.color ?? _iris,
            onTap: _selectCategory,
          ),
        ],
        const SizedBox(height: 20),
        _SheetValidationMessage(_error),
        _SheetPrimaryButton(
            label: confirming ? 'Подтвердить' : 'Сохранить', onPressed: _save),
      ],
    );
  }
}
