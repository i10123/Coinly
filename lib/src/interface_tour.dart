part of '../main.dart';

class _InterfaceTourOverlay extends StatelessWidget {
  const _InterfaceTourOverlay({
    required this.step,
    required this.ready,
    required this.onAdvance,
    required this.target,
  });

  final int step;
  final bool ready;
  final VoidCallback onAdvance;
  final Rect? target;

  ({String title, String text, bool arrowDown}) get _content => switch (step) {
        0 => (
            title: 'Общий баланс',
            text: 'Здесь всегда видно, сколько денег на всех ваших счетах.',
            arrowDown: false,
          ),
        1 => (
            title: 'Ваши счета',
            text:
                'Карточки показывают остаток на карте, наличных и накоплениях. Их можно добавлять и редактировать.',
            arrowDown: false,
          ),
        2 => (
            title: 'Быстрые действия',
            text:
                'Расход, доход и перевод добавляются отсюда всего за несколько шагов.',
            arrowDown: false,
          ),
        3 => (
            title: 'Теперь попробуйте сами',
            text:
                'Нажмите вкладку «Операции» внизу. Этот шаг нужно выполнить вручную.',
            arrowDown: true,
          ),
        4 => (
            title: 'История операций',
            text:
                'Здесь хранятся все записи. Можно выбрать месяц, отфильтровать их и открыть любую для редактирования.',
            arrowDown: false,
          ),
        _ => (
            title: 'Редактирование операции',
            text:
                'Нажмите на любую запись, чтобы открыть её и при необходимости изменить или удалить. Новые операции добавляются через быстрые действия на главной.',
            arrowDown: false,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final content = _content;
    final topInset = MediaQuery.paddingOf(context).top;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: ready ? onAdvance : null,
      child: CustomPaint(
        painter: _TourSpotlightPainter(target: target),
        child: CustomSingleChildLayout(
          delegate: _TourMessagePosition(target, topInset, content.arrowDown),
          child: SingleChildScrollView(
            key: ValueKey(step),
            primary: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SummaryCard(
                  accent: colors.primary,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(content.title, style: theme.titleMedium)),
                      const SizedBox(height: 8),
                      Text(
                        content.text,
                        style:
                            theme.bodyMedium?.copyWith(color: colors.onSurface),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${step + 1} / 6',
                              style: theme.labelMedium
                                  ?.copyWith(color: colors.primary)),
                          if (!content.arrowDown)
                            FilledButton.tonal(
                              onPressed: ready ? onAdvance : null,
                              child: Text(step == 5 ? 'Понятно' : 'Далее'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (content.arrowDown)
                  const Align(
                    alignment: Alignment(-.4, 0),
                    child: Icon(Icons.arrow_downward_rounded,
                        color: _amber, size: 32),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TourMessagePosition extends SingleChildLayoutDelegate {
  const _TourMessagePosition(this.target, this.topInset, this.arrowDown);

  final Rect? target;
  final double topInset;
  final bool arrowDown;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints
          .loosen()
          .deflate(EdgeInsets.fromLTRB(20, topInset + 8, 20, 8));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minTop = topInset + 8;
    final maxTop = math.max(minTop, size.height - childSize.height - 8);
    final below = (target?.bottom ?? size.height / 2) + 16;
    final above = (target?.top ?? size.height / 2) - childSize.height - 16;
    final top = arrowDown ? maxTop : (below <= maxTop ? below : above);
    return Offset(
        (size.width - childSize.width) / 2, top.clamp(minTop, maxTop));
  }

  @override
  bool shouldRelayout(covariant _TourMessagePosition oldDelegate) =>
      target != oldDelegate.target ||
      topInset != oldDelegate.topInset ||
      arrowDown != oldDelegate.arrowDown;
}

class _TourSpotlightPainter extends CustomPainter {
  const _TourSpotlightPainter({required this.target});

  final Rect? target;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Path()..addRect(Offset.zero & size);
    final area = target;
    if (area != null) {
      final highlight =
          RRect.fromRectAndRadius(area.inflate(5), const Radius.circular(22));
      shade
        ..addRRect(highlight)
        ..fillType = PathFillType.evenOdd;
      canvas.drawRRect(
        highlight,
        Paint()
          ..color = _amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
    canvas.drawPath(shade, Paint()..color = const Color(0x8A000000));
  }

  @override
  bool shouldRepaint(covariant _TourSpotlightPainter oldDelegate) =>
      oldDelegate.target != target;
}
