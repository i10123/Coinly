part of '../main.dart';

Future<T?> _showCoinlySheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool dismissible = true,
  bool smoothKeyboard = false,
  AnimationStyle? animationStyle,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      showDragHandle: dismissible,
      sheetAnimationStyle: animationStyle,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? _surface
          : Colors.white,
      builder: (context) {
        final animateKeyboard = smoothKeyboard &&
            Theme.of(context).platform == TargetPlatform.android &&
            !MediaQuery.disableAnimationsOf(context);
        final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
        final content = SafeArea(
          top: false,
          bottom: !animateKeyboard,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .8),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: builder(context),
            ),
          ),
        );
        if (!animateKeyboard) {
          return Padding(
            padding: EdgeInsets.only(bottom: keyboardHeight),
            child: content,
          );
        }
        // Move the navigation-bar and keyboard spacing together as the IME opens.
        return AnimatedPadding(
          duration: const Duration(milliseconds: 16),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(
            bottom: math.max(
              keyboardHeight,
              MediaQuery.viewPaddingOf(context).bottom,
            ),
          ),
          child: content,
        );
      },
    );

class _SheetHeading extends StatelessWidget {
  const _SheetHeading({
    required this.title,
    required this.icon,
    this.color = _amber,
    this.onClose,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _OptionIcon(icon: icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
              ),
            ),
          ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              style: IconButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              icon: const Icon(Icons.close_rounded),
              tooltip: _tr('Закрыть'),
            ),
        ],
      );
}

Future<bool?> _confirmCoinlyAction(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? description,
  String cancelLabel = 'Отмена',
  IconData icon = Icons.info_outline_rounded,
  bool destructive = false,
  bool dismissible = true,
}) =>
    _showCoinlySheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: title,
            icon: icon,
            color: destructive ? _coral : _amber,
          ),
          if (description != null) ...[
            const SizedBox(height: 12),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          ],
          const SizedBox(height: 20),
          _SheetPrimaryButton(
            label: confirmLabel,
            color: destructive ? _coral : _amber,
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            child: Text(cancelLabel),
          ),
        ],
      ),
      dismissible: dismissible,
    );

Future<String?> _showCategoryNameSheet(BuildContext context, String? initial) {
  var name = initial ?? '';
  return _showCoinlySheet<String>(
    context,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHeading(
          title: initial == null ? 'Новая категория' : 'Название категории',
          icon: Icons.sell_outlined,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 16),
        TextFormField(
          autofocus: true,
          initialValue: name,
          decoration: InputDecoration(hintText: _tr('Например, Обучение')),
          textInputAction: TextInputAction.done,
          onChanged: (value) => name = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        const SizedBox(height: 16),
        _SheetPrimaryButton(
          label: 'Сохранить',
          onPressed: () => Navigator.pop(context, name.trim()),
        ),
      ],
    ),
  );
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.detail,
    this.trailing,
  });

  final Widget label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final Widget? detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).brightness == Brightness.dark
            ? _surfaceHigh
            : const Color(0xFFF2F4F7),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: _OptionIcon(icon: icon, color: color),
          title: label,
          subtitle: detail,
          trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}

class _OptionIcon extends StatelessWidget {
  const _OptionIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: color),
      );
}

Future<BudgetAccount?> _pickCoinlyAccount(
  BuildContext context,
  List<BudgetAccount> accounts,
  BudgetAccount? selected,
) {
  FocusScope.of(context).unfocus();
  return _showCoinlySheet<BudgetAccount>(
      context,
      (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Выберите счёт',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              for (final account in accounts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SheetOption(
                    label: material.Text(account.name),
                    detail: MoneyText(_money(account.balance)),
                    icon: account.icon,
                    color: account.color,
                    trailing: account == selected
                        ? const Icon(Icons.check_circle_rounded, color: _amber)
                        : const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, account),
                  ),
                ),
            ],
          ));
}

class _SheetValidationMessage extends StatelessWidget {
  const _SheetValidationMessage(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) => switch (message) {
        final text? => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        null => const SizedBox.shrink(),
      };
}

class _SheetPrimaryButton extends StatelessWidget {
  const _SheetPrimaryButton({
    required this.label,
    required this.onPressed,
    this.color = _amber,
  });

  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: _navy,
            minimumSize: const Size.fromHeight(52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: onPressed,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: _navy,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      );
}
