part of '../main.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.balance,
    required this.transactions,
    required this.accounts,
    required this.goals,
    required this.quickExpenses,
    required this.categories,
    required this.onOpenDebts,
    required this.scrollController,
    required this.onAdd,
    required this.onAccountTap,
    required this.onAddQuickExpense,
    required this.onRunQuickExpense,
    required this.onAddGoal,
    required this.onEditGoal,
    required this.onShowAll,
    required this.onShowAccounts,
    required this.onSettings,
    this.onScanReceipt,
    this.onCreateFirstAccount,
    this.onEditTransaction,
    this.onDepositGoal,
    this.tourBalanceKey,
    this.tourAccountsKey,
    this.tourActionsKey,
  });
  final double balance;
  final List<MoneyTransaction> transactions;
  final List<BudgetAccount> accounts;
  final List<SavingsGoal> goals;
  final List<QuickExpense> quickExpenses;
  final List<FinanceCategory> categories;
  final ValueChanged<DebtDirection> onOpenDebts;
  final ScrollController scrollController;
  final ValueChanged<TransactionKind> onAdd;
  final ValueChanged<BudgetAccount> onAccountTap;
  final VoidCallback onAddQuickExpense;
  final ValueChanged<QuickExpense> onRunQuickExpense;
  final VoidCallback onAddGoal;
  final ValueChanged<SavingsGoal> onEditGoal;
  final ValueChanged<SavingsGoal>? onDepositGoal;
  final VoidCallback onShowAll;
  final VoidCallback onShowAccounts;
  final VoidCallback onSettings;
  final VoidCallback? onScanReceipt;
  final VoidCallback? onCreateFirstAccount;
  final ValueChanged<MoneyTransaction>? onEditTransaction;
  final GlobalKey? tourBalanceKey, tourAccountsKey, tourActionsKey;

  @override
  Widget build(BuildContext context) {
    final month = analyticsRange(AnalyticsPeriod.month, DateTime.now());
    final monthTransactions =
        transactions.where((item) => month.contains(_dateOf(item)));
    final recent = _transactionsNewestFirst(
      transactions.where((item) => item.movesMoney),
    ).take(3).toList();
    final (:income, :expense) = _incomeAndExpenses(monthTransactions);
    final accountNames = {for (final account in accounts) account.name};
    double? monthChange;
    for (final transaction in monthTransactions) {
      for (final delta in _transactionAccountDeltas(transaction).entries) {
        if (accountNames.contains(delta.key)) {
          monthChange = (monthChange ?? 0) + delta.value;
        }
      }
    }
    return PageFrame(
      controller: scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TopLine(onSettings: onSettings, onScanReceipt: onScanReceipt),
          const SizedBox(height: 20),
          BalanceGoalsCarousel(
            key: tourBalanceKey,
            balance: balance,
            monthChange: monthChange,
            goals: goals,
            onShowAccounts: onShowAccounts,
            onAddGoal: onAddGoal,
            onEditGoal: onEditGoal,
            onDepositGoal: onDepositGoal,
          ),
          const SizedBox(height: 16),
          const _SectionTitle(title: 'Быстрые действия'),
          const SizedBox(height: 12),
          Row(
            key: tourActionsKey,
            children: [
              Expanded(
                child: ActionTile(
                  icon: Icons.remove_rounded,
                  text: 'Расход',
                  color: _coral,
                  onTap: () => onAdd(TransactionKind.expense),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionTile(
                  icon: Icons.add_rounded,
                  text: 'Доход',
                  color: _mint,
                  onTap: () => onAdd(TransactionKind.income),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionTile(
                  icon: Icons.swap_horiz_rounded,
                  text: 'Перевод',
                  color: _iris,
                  onTap: () => onAdd(TransactionKind.transfer),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionTitle(title: 'Счета', action: ''),
          const SizedBox(height: 8),
          KeyedSubtree(
            key: tourAccountsKey,
            child: accounts.isEmpty
                ? _CreateFirstAccountButton(
                    onPressed: onCreateFirstAccount ?? onShowAccounts,
                  )
                : AccountsOverview(
                    accounts: accounts, onAccountTap: onAccountTap),
          ),
          const SizedBox(height: 16),
          const _SectionTitle(title: 'За месяц'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: MiniStat(
                  label: 'Доходы',
                  value: '+ ${_money(income)}',
                  icon: Icons.north_east_rounded,
                  color: _mint,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MiniStat(
                  label: 'Расходы',
                  value: '− ${_money(expense)}',
                  icon: Icons.south_west_rounded,
                  color: _coral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          _QuickExpenseStrip(
            templates: quickExpenses,
            categories: categories,
            onAdd: onAddQuickExpense,
            onTap: onRunQuickExpense,
          ),
          const SizedBox(height: 24),
          _DebtDashboardCards(transactions: transactions, onOpen: onOpenDebts),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Последние операции',
            action: 'Все',
            onTap: onShowAll,
          ),
          const SizedBox(height: 8),
          _Card(
            padding:
                recent.isEmpty ? const EdgeInsets.all(14) : EdgeInsets.zero,
            child: recent.isEmpty
                ? Row(
                    children: [
                      const _OptionIcon(
                          icon: Icons.receipt_long_outlined, color: _iris),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Нет операций за этот период',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      for (final (index, item) in recent.indexed) ...[
                        if (index > 0) const Divider(height: 1, indent: 64),
                        TransactionTile(
                          item: item,
                          onTap: onEditTransaction == null
                              ? null
                              : () => onEditTransaction!(item),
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

class _TopLine extends StatelessWidget {
  const _TopLine({required this.onSettings, this.onScanReceipt});
  final VoidCallback onSettings;
  final VoidCallback? onScanReceipt;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          const _CoinlyMark(size: 41),
          const SizedBox(width: 11),
          const Expanded(
            child: Text(
              'Coinly',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 26, letterSpacing: -1),
            ),
          ),
          if (onScanReceipt != null) ...[
            IconButton.filledTonal(
              onPressed: onScanReceipt,
              tooltip: _tr('Сканировать чек'),
              icon: const _CoinlyIcon(Icons.qr_code_scanner_rounded),
            ),
            const SizedBox(width: 6),
          ],
          IconButton.filledTonal(
            onPressed: onSettings,
            tooltip: _tr('Настройки'),
            icon: const _CoinlyIcon(Icons.settings_outlined),
          ),
        ],
      );
}

class BalanceCard extends StatefulWidget {
  const BalanceCard(
      {super.key,
      required this.balance,
      required this.monthChange,
      required this.onShowAccounts});
  final double balance;
  final double? monthChange;
  final VoidCallback onShowAccounts;
  @override
  State<BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<BalanceCard>
    with AutomaticKeepAliveClientMixin<BalanceCard> {
  bool visible = true;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final monthChange = widget.monthChange;
    final english = _appLanguage == AppLanguage.english;
    final monthLabel = _tr('За месяц').toLowerCase();
    final theme = Theme.of(context);
    return _Cover(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Общий баланс',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => visible = !visible),
                tooltip: _tr(visible ? 'Скрыть баланс' : 'Показать баланс'),
                icon: _CoinlyIcon(
                  visible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: .1),
                  foregroundColor: _ink,
                ),
              ),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: _motionDuration(context, _quickMotion),
              switchInCurve: _motionCurve,
              layoutBuilder: (currentChild, _) =>
                  currentChild ?? const SizedBox.shrink(),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Align(
                alignment: Alignment.centerLeft,
                key: ValueKey(visible),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MoneyText(
                    visible ? _money(widget.balance) : '••••••',
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 48,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2.25,
                      color: _ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: !visible
                      ? const _Pill(
                          icon: Icons.visibility_off_outlined,
                          text: 'Баланс скрыт',
                          color: _ink,
                        )
                      : Tooltip(
                          message: english
                              ? 'Monthly change in account balances. Goal contributions and debts that move money affect this total. Transfers between your accounts cancel out.'
                              : 'Изменение остатков на счетах за месяц. Пополнения целей и движения денег по долгам меняют итог. Переводы между своими счетами взаимно компенсируются.',
                          child: _Pill(
                            icon: switch (monthChange) {
                              null => Icons.hourglass_empty_rounded,
                              >= 0 => Icons.trending_up_rounded,
                              _ => Icons.trending_down_rounded,
                            },
                            text: monthChange == null
                                ? 'Нет операций за месяц'
                                : '${monthChange >= 0 ? '+' : '−'}${_money(monthChange.abs())} $monthLabel',
                            color: monthChange == null
                                ? _ink
                                : monthChange >= 0
                                    ? _mint
                                    : _coral,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: widget.onShowAccounts,
                tooltip: _tr('Счета'),
                style: IconButton.styleFrom(
                  backgroundColor: _iris,
                  foregroundColor: _navy,
                ),
                icon: const _CoinlyIcon(Icons.arrow_outward_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BalanceGoalsCarousel extends StatefulWidget {
  const BalanceGoalsCarousel({
    super.key,
    required this.balance,
    required this.monthChange,
    required this.goals,
    required this.onShowAccounts,
    required this.onAddGoal,
    required this.onEditGoal,
    this.onDepositGoal,
  });

  final double balance;
  final double? monthChange;
  final List<SavingsGoal> goals;
  final VoidCallback onShowAccounts;
  final VoidCallback onAddGoal;
  final ValueChanged<SavingsGoal> onEditGoal;
  final ValueChanged<SavingsGoal>? onDepositGoal;

  @override
  State<BalanceGoalsCarousel> createState() => _BalanceGoalsCarouselState();
}

class _BalanceGoalsCarouselState extends State<BalanceGoalsCarousel> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = math.max(2, widget.goals.length + 1);
    final textGrowth =
        math.max(0.0, MediaQuery.textScalerOf(context).scale(16) - 16);
    return Column(
      children: [
        SizedBox(
          height: 212 + textGrowth * 4,
          child: PageView.builder(
            controller: _controller,
            itemCount: count,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) {
              if (index == 0) {
                return BalanceCard(
                  balance: widget.balance,
                  monthChange: widget.monthChange,
                  onShowAccounts: widget.onShowAccounts,
                );
              }
              if (widget.goals.isEmpty) {
                return _EmptyGoalsCard(onAddGoal: widget.onAddGoal);
              }
              final goal = widget.goals[index - 1];
              return _SavingsGoalCard(
                goal: goal,
                onTap: () => widget.onEditGoal(goal),
                onAddGoal: widget.onAddGoal,
                onDeposit: widget.onDepositGoal == null
                    ? null
                    : () => widget.onDepositGoal!(goal),
              );
            },
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _PageIndicator(
                selected: math.min(_page, count - 1),
                count: count,
              ),
            ),
            TextButton.icon(
              onPressed: () {
                final target = _page == 0 ? 1 : 0;
                final duration = _motionDuration(context, _quickMotion);
                if (duration == Duration.zero) {
                  _controller.jumpToPage(target);
                } else {
                  _controller.animateToPage(target,
                      duration: duration, curve: _motionCurve);
                }
              },
              icon: _CoinlyIcon(
                  _page == 0
                      ? Icons.savings_outlined
                      : Icons.account_balance_wallet_outlined,
                  size: 18),
              label: Text(_page == 0 ? 'Цели' : 'Баланс'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.selected, required this.count});

  final int selected;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = _appLanguage == AppLanguage.english
        ? 'Slide ${selected + 1} of $count'
        : 'Слайд ${selected + 1} из $count';
    if (count > 5) {
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Center(
          child: material.Text(
            '${selected + 1} / $count',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      );
    }
    return Semantics(
      label: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          final active = index == selected;
          return AnimatedContainer(
            duration: _motionDuration(context, _quickMotion),
            curve: _motionCurve,
            width: active ? 17 : 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: active ? colors.primary : colors.outlineVariant,
              borderRadius: BorderRadius.circular(10),
            ),
          );
        }),
      ),
    );
  }
}

class _EmptyGoalsCard extends StatelessWidget {
  const _EmptyGoalsCard({required this.onAddGoal});

  final VoidCallback onAddGoal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accentFor(context, _mint);
    return Material(
      color: theme.colorScheme.surface,
      shape: _panelShape(context, radius: 22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAddGoal,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _OptionIcon(icon: Icons.savings_outlined, color: accent),
              const SizedBox(height: 8),
              Text('Первая цель накопления',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  'Добавьте сумму и следите за прогрессом здесь.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 8),
              Text('Добавить цель',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingsGoalCard extends StatelessWidget {
  const _SavingsGoalCard({
    required this.goal,
    required this.onTap,
    required this.onAddGoal,
    this.onDeposit,
  });

  final SavingsGoal goal;
  final VoidCallback onTap;
  final VoidCallback onAddGoal;
  final VoidCallback? onDeposit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = _accentFor(context, goal.color);
    final progress = goal.progress;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: _SummaryCard(
        accent: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  'Цель накопления',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(color: accent),
                ),
              ),
              IconButton(
                onPressed: onAddGoal,
                tooltip: _tr('Добавить цель накопления'),
                icon: const _CoinlyIcon(Icons.add_rounded, size: 19),
                visualDensity: VisualDensity.compact,
              ),
              Text('${(progress * 100).round()}%',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent)),
            ]),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: material.Text(
                  goal.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            BudgetBar(value: progress, color: accent),
            const SizedBox(height: 5),
            Row(children: [
              Expanded(
                child: FittedBox(
                  alignment: AlignmentDirectional.centerStart,
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    MoneyText(_money(goal.saved),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(_appLanguage == AppLanguage.english ? ' of ' : ' из ',
                        style: TextStyle(color: colors.onSurfaceVariant)),
                    MoneyText(_money(goal.target),
                        style: TextStyle(color: colors.onSurfaceVariant)),
                  ]),
                ),
              ),
              if (onDeposit != null)
                IconButton.filledTonal(
                  tooltip: _tr('Пополнить цель'),
                  onPressed: onDeposit,
                  icon: const _CoinlyIcon(Icons.savings_outlined, size: 19),
                ),
              IconButton(
                tooltip: _tr('Редактировать цель'),
                onPressed: onTap,
                icon: const _CoinlyIcon(Icons.edit_outlined, size: 19),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CoinlyIcon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}

class AccountsOverview extends StatefulWidget {
  const AccountsOverview({
    super.key,
    required this.accounts,
    required this.onAccountTap,
  });
  final List<BudgetAccount> accounts;
  final ValueChanged<BudgetAccount> onAccountTap;

  @override
  State<AccountsOverview> createState() => _AccountsOverviewState();
}

class _CreateFirstAccountButton extends StatelessWidget {
  const _CreateFirstAccountButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: const _CoinlyIcon(Icons.account_balance_wallet_outlined),
          label: const Text('Создать первый счёт'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      );
}

class _AccountsOverviewState extends State<AccountsOverview> {
  final _pageController = PageController();
  var _pageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _accountRow(int start, int columns) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = start; index < start + columns; index++) ...[
            if (index > start) const SizedBox(width: 10),
            if (index < widget.accounts.length)
              Expanded(
                child: _AccountOverviewCard(
                  account: widget.accounts[index],
                  onTap: () => widget.onAccountTap(widget.accounts[index]),
                ),
              )
            else
              const Spacer(),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final textGrowth =
        math.max(0.0, MediaQuery.textScalerOf(context).scale(14) - 14);
    return LayoutBuilder(builder: (context, constraints) {
      if (widget.accounts.isEmpty) return const SizedBox.shrink();
      final perPage = constraints.maxWidth < 320 || textGrowth > 4 ? 2 : 3;
      final columns = math.min(perPage, widget.accounts.length);
      final cardWidth = (constraints.maxWidth - 10 * (columns - 1)) / columns;
      final nameHeight = _accountNameHeight(
        context,
        widget.accounts,
        _accountOverviewNameStyle,
        cardWidth - 24,
      );
      final cardHeight =
          73 + nameHeight + MediaQuery.textScalerOf(context).scale(14) * 1.5;
      final pageCount = (widget.accounts.length / perPage).ceil();
      if (pageCount <= 1) {
        return SizedBox(
          height: cardHeight,
          child: _accountRow(0, columns),
        );
      }
      final selected = math.min(_pageIndex, pageCount - 1);
      return Column(children: [
        SizedBox(
          height: cardHeight,
          child: PageView.builder(
            controller: _pageController,
            itemCount: pageCount,
            onPageChanged: (index) => setState(() => _pageIndex = index),
            itemBuilder: (context, page) =>
                _accountRow(page * perPage, columns),
          ),
        ),
        const SizedBox(height: 10),
        _PageIndicator(selected: selected, count: pageCount),
      ]);
    });
  }
}

const _accountOverviewNameStyle =
    TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700);

class _AccountOverviewCard extends StatelessWidget {
  const _AccountOverviewCard({required this.account, required this.onTap});
  final BudgetAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
      message: _tr('Добавить расход'),
      child: _Card(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _OptionIcon(icon: account.icon, color: account.color),
          const SizedBox(height: 6),
          Expanded(
            child: material.Text(
              account.name,
              style: _accountOverviewNameStyle,
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: MoneyText(_money(account.balance),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14)),
            ),
          ),
        ]),
      ));
}

class MiniStat extends StatelessWidget {
  const MiniStat({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label, value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => _Card(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionIcon(icon: icon, color: color),
            const SizedBox(height: 9),
            _Total(text: label, amount: value, color: color),
          ],
        ),
      );
}

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => _Card(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            _OptionIcon(icon: icon, color: color),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
}

class _Total extends StatelessWidget {
  const _Total({
    required this.text,
    required this.amount,
    required this.color,
    this.prominent = false,
  });
  final String text, amount;
  final Color color;
  final bool prominent;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(amount,
              style: (prominent
                      ? theme.textTheme.headlineMedium
                      : theme.textTheme.titleMedium)
                  ?.copyWith(
                color: prominent
                    ? theme.colorScheme.onSurface
                    : _accentFor(context, color),
                fontWeight: FontWeight.w800,
              )),
        ),
      ],
    );
  }
}
