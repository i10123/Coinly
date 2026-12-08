part of '../main.dart';

/// Money set aside for a savings goal from one of the accounts.
class GoalDeposit {
  const GoalDeposit(this.amount, this.account);

  final double amount;
  final BudgetAccount account;
}

/// Creates the operation that moves [deposit] into [goal].
MoneyTransaction goalDepositTransaction(
  SavingsGoal goal,
  GoalDeposit deposit,
  DateTime date,
) =>
    MoneyTransaction(
      _goalDepositTitle(goal.name),
      '${deposit.account.name} · ${_operationDateLabel(date)}',
      -deposit.amount,
      Icons.savings_rounded,
      goal.color,
      kind: TransactionKind.savings,
      account: deposit.account.name,
      date: date,
      goal: goal.name,
    );

class GoalDepositSheet extends StatefulWidget {
  const GoalDepositSheet({
    super.key,
    required this.goal,
    required this.accounts,
  });

  final SavingsGoal goal;
  final List<BudgetAccount> accounts;

  @override
  State<GoalDepositSheet> createState() => _GoalDepositSheetState();
}

class _GoalDepositSheetState extends State<GoalDepositSheet> {
  final _amount = TextEditingController();
  late BudgetAccount _account;
  String? _error;

  double get _remaining => math.max(
        0,
        double.parse(
            (widget.goal.target - widget.goal.saved).toStringAsFixed(2)),
      );

  @override
  void initState() {
    super.initState();
    // Prefer an account that already has money on it.
    _account = widget.accounts.firstWhere(
      (account) => account.balance > 0,
      orElse: () => widget.accounts.first,
    );
    final remaining = _remaining;
    if (remaining > 0 && remaining <= _account.balance) {
      _amount.text = remaining.toStringAsFixed(2).replaceAll('.', ',');
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final value = _parseAmount(_amount.text);
    if (value == null || !value.isFinite || value <= 0) {
      setState(() => _error = 'Введите сумму больше нуля');
      return;
    }
    Navigator.pop(context, GoalDeposit(value, _account));
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final remaining = _remaining;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SheetHeading(
          title: 'Отложить в цель',
          icon: Icons.savings_outlined,
          color: goal.color,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 14),
        _SummaryCard(
          accent: goal.color,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    material.Text(
                      goal.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Осталось накопить',
                      style:
                          TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: MoneyText(
                    _money(remaining),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: _accentFor(context, goal.color),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_moneyInputFormatter],
          autofocus: true,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            labelText: _tr('Сумма'),
            hintText: '0,00',
            suffixIcon: const _CurrencyInputSuffix(),
          ),
        ),
        const SizedBox(height: 18),
        AccountChoiceGroup(
          label: 'Списать со счёта',
          accounts: widget.accounts,
          selected: _account,
          onChanged: (account) => setState(() => _account = account),
        ),
        const SizedBox(height: 10),
        Text(
          'Сумма уменьшит остаток счёта и прибавится к накопленному. В расходы она не попадёт.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        _SheetValidationMessage(_error),
        _SheetPrimaryButton(label: 'Отложить', onPressed: _save),
      ],
    );
  }
}
