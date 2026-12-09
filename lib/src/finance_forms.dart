part of '../main.dart';

class TransactionEditorResult {
  const TransactionEditorResult.save(this.transaction)
      : deleteRequested = false;
  const TransactionEditorResult.delete()
      : transaction = null,
        deleteRequested = true;

  final MoneyTransaction? transaction;
  final bool deleteRequested;
}

class AddTransactionSheet extends StatefulWidget {
  const AddTransactionSheet(
      {super.key,
      required this.initial,
      required this.accounts,
      required this.categories,
      this.initialAccount,
      this.transaction});
  final TransactionKind initial;
  final List<BudgetAccount> accounts;
  final List<FinanceCategory> categories;
  final BudgetAccount? initialAccount;
  final MoneyTransaction? transaction;
  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  late TransactionKind kind;
  late BudgetAccount account;
  late BudgetAccount source;
  late FinanceCategory category;
  late final List<FinanceCategory> _categoryChoices;
  late DateTime date;
  final amount = TextEditingController();
  final title = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final transaction = widget.transaction;
    kind = transaction?.kind ?? widget.initial;
    final accountName = transaction?.account ?? widget.initialAccount?.name;
    account = widget.accounts.firstWhere(
      (item) => item.name == accountName,
      orElse: () => widget.accounts.first,
    );
    source = widget.accounts.firstWhere(
      (item) => item.name == transaction?.fromAccount,
      orElse: () => widget.accounts.firstWhere(
        (item) => item != account,
        orElse: () => account,
      ),
    );
    _categoryChoices = _categoriesWithHistory(
      widget.categories,
      [if (transaction != null) transaction],
    );
    category = _categoryChoices.firstWhere(
      (item) => item.name == transaction?.categoryName,
      orElse: () => _categoryChoices.first,
    );
    date = transaction == null ? DateTime.now() : _dateOf(transaction);
    if (transaction != null) {
      amount.text =
          transaction.amount.abs().toStringAsFixed(2).replaceAll('.', ',');
      final defaultTitle = switch (transaction.kind) {
        TransactionKind.expense => transaction.categoryName,
        TransactionKind.income => 'Доход',
        _ => 'Перевод',
      };
      if (transaction.title != defaultTitle) {
        title.text = transaction.title;
      }
    }
  }

  @override
  void dispose() {
    amount.dispose();
    title.dispose();
    super.dispose();
  }

  void _save() {
    final value = _parseAmount(amount.text);
    if (value == null || !value.isFinite || value <= 0) {
      setState(() => _error = 'Введите сумму операции');
      return;
    }
    final transferring = kind == TransactionKind.transfer;
    if (transferring && source.name == account.name) {
      setState(() => _error = 'Выберите разные счета');
      return;
    }
    final (defaultTitle, icon, color) = switch (kind) {
      TransactionKind.expense => (category.name, category.icon, category.color),
      TransactionKind.income => ('Доход', Icons.account_balance_rounded, _mint),
      _ => ('Перевод', Icons.swap_horiz_rounded, _iris),
    };
    final comment = title.text.trim();
    Navigator.pop(
      context,
      TransactionEditorResult.save(MoneyTransaction(
        comment.isEmpty ? defaultTitle : comment,
        transferring
            ? '${source.name} → ${account.name}'
            : '${account.name} · ${_operationDateLabel(date)}',
        kind == TransactionKind.expense ? -value : value,
        icon,
        color,
        kind: kind,
        account: account.name,
        fromAccount: transferring ? source.name : null,
        date: date,
        category: kind == TransactionKind.expense ? category.name : null,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHeading(
          title: widget.transaction == null
              ? 'Новая операция'
              : 'Редактировать операцию',
          icon: Icons.receipt_long_rounded,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 12),
        PillSelector<TransactionKind>(
          value: kind,
          onChanged: (value) => setState(() => kind = value),
          options: const [
            SelectorOption(TransactionKind.expense, 'Расход'),
            SelectorOption(TransactionKind.income, 'Доход'),
            SelectorOption(TransactionKind.transfer, 'Перевод'),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: amount,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          inputFormatters: [_moneyInputFormatter],
          autofocus: true,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -.85,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            prefixIcon: const _CurrencyInputPrefix(),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 30, minHeight: 0),
            labelText: _tr('Сумма'),
            hintText: '0,00',
          ),
        ),
        if (kind == TransactionKind.expense) ...[
          const SizedBox(height: 16),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Категория',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          ChoiceGrid(
              items: _categoryChoices
                  .map((item) => SoftChoiceChip(
                        label: _categoryLabel(item.name, item.icon),
                        icon: item.icon,
                        color: item.color,
                        selected: category == item,
                        onTap: () => setState(() => category = item),
                      ))
                  .toList()),
        ],
        const SizedBox(height: 14),
        TextField(
            controller: title,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            maxLines: 1,
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
                labelText: _tr('Комментарий (необязательно)'),
                prefixIcon: Icon(Icons.edit_outlined))),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _chooseDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 17),
            label: Text(_operationDateLabel(date)),
          ),
        ),
        const SizedBox(height: 16),
        if (kind == TransactionKind.transfer) ...[
          AccountChoiceGroup(
              label: 'Откуда',
              accounts: widget.accounts,
              selected: source,
              onChanged: (item) => setState(() => source = item)),
          const SizedBox(height: 14),
          AccountChoiceGroup(
              label: 'Куда',
              accounts: widget.accounts,
              selected: account,
              onChanged: (item) => setState(() => account = item)),
        ] else if (kind == TransactionKind.income) ...[
          AccountChoiceGroup(
              label: 'Куда поступили',
              accounts: widget.accounts,
              selected: account,
              onChanged: (item) => setState(() => account = item)),
        ] else
          AccountChoiceGroup(
              label: 'Списать со счёта',
              accounts: widget.accounts,
              selected: account,
              onChanged: (item) => setState(() => account = item)),
      ],
    );
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetValidationMessage(_error),
        _SheetPrimaryButton(label: 'Сохранить операцию', onPressed: _save),
        if (widget.transaction != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () =>
                Navigator.pop(context, const TransactionEditorResult.delete()),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 19),
            label: const Text('Удалить операцию'),
          ),
        ],
      ],
    );

    return LayoutBuilder(builder: (context, constraints) {
      final dockActions =
          constraints.hasBoundedHeight && constraints.maxHeight >= 275;
      final form = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (dockActions)
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: fields,
              ),
            )
          else
            fields,
          const SizedBox(height: 12),
          actions,
        ],
      );
      return !constraints.hasBoundedHeight || dockActions
          ? form
          : SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: form,
            );
    });
  }

  Future<void> _chooseDate() async {
    final firstYear = math.min(2020, date.year);
    final lastYear = math.max(2100, date.year);
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(firstYear),
      lastDate: DateTime(lastYear, 12, 31),
    );
    if (mounted && selected != null) setState(() => date = selected);
  }
}

class AccountChoiceGroup extends StatelessWidget {
  const AccountChoiceGroup(
      {super.key,
      required this.label,
      required this.accounts,
      required this.selected,
      required this.onChanged});
  final String label;
  final List<BudgetAccount> accounts;
  final BudgetAccount selected;
  final ValueChanged<BudgetAccount> onChanged;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ChoiceGrid(
            items: accounts
                .map((item) => SoftChoiceChip(
                    label: item.name,
                    icon: item.icon,
                    color: item.color,
                    selected: item == selected,
                    onTap: () => onChanged(item)))
                .toList()),
      ]);
}

final _signedBalancePattern = RegExp(r'^-?\d{0,12}([,.]\d{0,2})?$');
final _balanceInputFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      _signedBalancePattern.hasMatch(newValue.text) ? newValue : oldValue,
);

class AccountEditResult {
  const AccountEditResult(this.name, this.balance) : deleteRequested = false;

  const AccountEditResult.delete()
      : name = '',
        balance = 0,
        deleteRequested = true;

  final String name;
  final double balance;
  final bool deleteRequested;
}

class EditAccountSheet extends StatefulWidget {
  const EditAccountSheet({
    super.key,
    required this.account,
    required this.existingNames,
  });

  final BudgetAccount account;
  final List<String> existingNames;

  @override
  State<EditAccountSheet> createState() => _EditAccountSheetState();
}

class _EditAccountSheetState extends State<EditAccountSheet> {
  late final TextEditingController name;
  late final TextEditingController balance;
  String? _error;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.account.name);
    balance = TextEditingController(
        text: widget.account.balance.toStringAsFixed(2).replaceAll('.', ','));
  }

  @override
  void dispose() {
    name.dispose();
    balance.dispose();
    super.dispose();
  }

  void _save() {
    final value = _parseAmount(balance.text);
    final updatedName = name.text.trim();
    if (updatedName.isEmpty) {
      setState(() => _error = 'Введите название счёта');
      return;
    }
    final duplicate = widget.existingNames.any((item) =>
        item != widget.account.name &&
        item.toLowerCase() == updatedName.toLowerCase());
    if (duplicate) {
      setState(() => _error = 'Счёт с таким названием уже есть');
      return;
    }
    if (value == null || !value.isFinite) {
      setState(() => _error = 'Введите корректную сумму');
      return;
    }
    Navigator.pop(context, AccountEditResult(updatedName, value));
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: 'Редактировать счёт',
            icon: Icons.account_balance_wallet_outlined,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 16),
          TextField(
              controller: name,
              autofocus: true,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: _tr('Название'))),
          const SizedBox(height: 8),
          TextField(
              controller: balance,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              inputFormatters: [_balanceInputFormatter],
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                  labelText: _tr('Баланс'),
                  suffixIcon: const _CurrencyInputSuffix())),
          const SizedBox(height: 22),
          _SheetValidationMessage(_error),
          _SheetPrimaryButton(label: 'Сохранить', onPressed: _save),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () =>
                Navigator.pop(context, const AccountEditResult.delete()),
            icon: const Icon(Icons.delete_outline_rounded, size: 19),
            label: const Text('Удалить счёт'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      );
}

class AddAccountSheet extends StatefulWidget {
  const AddAccountSheet({super.key, required this.existingNames});
  final List<String> existingNames;
  @override
  State<AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends State<AddAccountSheet> {
  final name = TextEditingController();
  final balance = TextEditingController();
  String type = 'Карта';
  String? _error;
  @override
  void dispose() {
    name.dispose();
    balance.dispose();
    super.dispose();
  }

  void _save() {
    final rawBalance = balance.text.trim();
    final value = rawBalance.isEmpty ? 0.0 : _parseAmount(rawBalance);
    final accountName = name.text.trim();
    if (accountName.isEmpty) {
      setState(() => _error = 'Введите название счёта');
      return;
    }
    if (accountName.length > 60) {
      setState(() => _error = 'Название счёта слишком длинное');
      return;
    }
    final duplicate = widget.existingNames
        .any((item) => item.toLowerCase() == accountName.toLowerCase());
    if (duplicate) {
      setState(() => _error = 'Счёт с таким названием уже есть');
      return;
    }
    if (value == null || !value.isFinite) {
      setState(() => _error = 'Введите корректную сумму');
      return;
    }
    final icon = switch (type) {
      'Карта' => Icons.credit_card_rounded,
      'Кошелёк' => Icons.account_balance_wallet_rounded,
      'Накопления' => Icons.savings_rounded,
      _ => Icons.account_balance_rounded,
    };
    Navigator.pop(
        context, BudgetAccount(accountName, type, value, icon, _iris));
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: 'Новый счёт',
            icon: Icons.account_balance_wallet_outlined,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 16),
          TextField(
              controller: name,
              autofocus: true,
              maxLength: 60,
              decoration: InputDecoration(
                  labelText: _tr('Название'),
                  hintText: _tr('Например, карта для покупок'))),
          const SizedBox(height: 12),
          _BottomSheetSelectField(
            label: 'Тип счёта',
            value: type,
            options: const [
              'Карта',
              'Кошелёк',
              'Накопления',
              'Банковский счёт'
            ],
            onChanged: (value) => setState(() => type = value),
          ),
          const SizedBox(height: 12),
          TextField(
              controller: balance,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              inputFormatters: [_balanceInputFormatter],
              decoration: InputDecoration(
                  labelText: _tr('Текущий баланс'),
                  suffixIcon: const _CurrencyInputSuffix())),
          const SizedBox(height: 22),
          _SheetValidationMessage(_error),
          _SheetPrimaryButton(label: 'Добавить счёт', onPressed: _save),
        ],
      );
}

class SavingsGoalSheet extends StatefulWidget {
  const SavingsGoalSheet({
    super.key,
    this.goal,
    required this.existingNames,
    this.minimumSaved = 0,
  });

  final SavingsGoal? goal;
  final Iterable<String> existingNames;
  final double minimumSaved;

  @override
  State<SavingsGoalSheet> createState() => _SavingsGoalSheetState();
}

class _SavingsGoalSheetState extends State<SavingsGoalSheet> {
  late final TextEditingController name;
  late final TextEditingController target;
  late final TextEditingController saved;
  String? _error;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    name = TextEditingController(text: goal?.name ?? '');
    target = TextEditingController(
      text: goal == null
          ? ''
          : goal.target.toStringAsFixed(2).replaceAll('.', ','),
    );
    saved = TextEditingController(
      text: goal == null
          ? ''
          : goal.saved.toStringAsFixed(2).replaceAll('.', ','),
    );
  }

  @override
  void dispose() {
    name.dispose();
    target.dispose();
    saved.dispose();
    super.dispose();
  }

  void _save() {
    final trimmedName = name.text.trim();
    final goalTarget = _parseAmount(target.text);
    final goalSaved =
        saved.text.trim().isEmpty ? 0.0 : _parseAmount(saved.text);
    if (trimmedName.isEmpty) {
      setState(() => _error = 'Введите название цели');
      return;
    }
    final originalName = widget.goal?.name.trim();
    final lowerName = trimmedName.toLowerCase();
    if (trimmedName != originalName &&
        widget.existingNames
            .any((item) => item.trim().toLowerCase() == lowerName)) {
      setState(() => _error = 'Цель с таким названием уже есть');
      return;
    }
    if (goalTarget == null || !goalTarget.isFinite || goalTarget <= 0) {
      setState(() => _error = 'Введите сумму цели больше нуля');
      return;
    }
    if (goalSaved == null || !goalSaved.isFinite) {
      setState(() => _error = 'Введите корректную сумму');
      return;
    }
    if (goalSaved < 0) {
      setState(() => _error = 'Накоплено не может быть отрицательным');
      return;
    }
    final minimumSaved = double.parse(widget.minimumSaved.toStringAsFixed(2));
    final existingSaved = widget.goal?.saved;
    final unchangedSaved = existingSaved != null &&
        goalSaved == double.parse(existingSaved.toStringAsFixed(2));
    if (goalSaved < minimumSaved && !unchangedSaved) {
      setState(() => _error = 'Накоплено меньше суммы пополнений со счетов');
      return;
    }
    Navigator.pop(
      context,
      SavingsGoal(
          trimmedName, goalTarget, goalSaved, widget.goal?.color ?? _mint),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: widget.goal == null ? 'Новая цель' : 'Изменить цель',
            icon: Icons.savings_outlined,
            color: widget.goal?.color ?? _mint,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: name,
            autofocus: true,
            maxLength: 48,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: _tr('Что хотите накопить?'),
              hintText: _tr('Например, новый телефон'),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: target,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            inputFormatters: [_moneyInputFormatter],
            decoration: InputDecoration(
              labelText: _tr('Сумма цели'),
              suffixIcon: const _CurrencyInputSuffix(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: saved,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [_moneyInputFormatter],
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: _tr('Уже накоплено'),
              hintText: '0',
              suffixIcon: const _CurrencyInputSuffix(),
            ),
          ),
          const SizedBox(height: 22),
          _SheetValidationMessage(_error),
          _SheetPrimaryButton(
            label: widget.goal == null ? 'Добавить цель' : 'Сохранить',
            onPressed: _save,
          ),
        ],
      );
}
