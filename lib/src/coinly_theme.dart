part of '../main.dart';

Duration _motionDuration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

ThemeData _coinlyTheme(bool dark) {
  final base = dark ? ThemeData.dark() : ThemeData.light();
  final background = dark ? _navy : const Color(0xFFF2F3F9);
  final colors = base.colorScheme.copyWith(
    primary: dark ? _iris : const Color(0xFF434BC4),
    onPrimary: dark ? const Color(0xFF161A43) : Colors.white,
    primaryContainer: dark ? const Color(0xFF343867) : const Color(0xFFE2E5FF),
    onPrimaryContainer:
        dark ? const Color(0xFFDEE1FF) : const Color(0xFF282D83),
    secondary: dark ? _mint : const Color(0xFF246A59),
    secondaryContainer:
        dark ? const Color(0xFF2C3247) : const Color(0xFFE7E9F6),
    onSecondaryContainer: dark ? _ink : const Color(0xFF2B3352),
    tertiary: dark ? const Color(0xFFC1C8E1) : const Color(0xFF4C5678),
    surface: dark ? _surface : Colors.white,
    surfaceContainerLowest: dark ? _navy : const Color(0xFFFCFCFF),
    surfaceContainerLow:
        dark ? const Color(0xFF161A25) : const Color(0xFFF7F7FC),
    surfaceContainer: dark ? const Color(0xFF202433) : const Color(0xFFECEEF7),
    surfaceContainerHigh:
        dark ? const Color(0xFF262A3A) : const Color(0xFFE6E9F5),
    surfaceContainerHighest: dark ? _surfaceHigh : const Color(0xFFE1E4F1),
    onSurface: dark ? _ink : const Color(0xFF181B30),
    onSurfaceVariant: dark ? _muted : const Color(0xFF515B76),
    outline: dark ? const Color(0xFF798098) : const Color(0xFF777F99),
    outlineVariant: dark ? const Color(0xFF353B50) : const Color(0xFFDCE0EF),
    inverseSurface: dark ? _ink : _navy,
    onInverseSurface: dark ? _navy : _ink,
    error: dark ? _coral : const Color(0xFF9B4038),
    surfaceTint: Colors.transparent,
  );
  final outline =
      BorderSide(color: colors.outlineVariant.withValues(alpha: .5));
  final textTheme = base.textTheme.apply(
    fontFamily: 'Manrope',
    fontFamilyFallback: const ['nbrb'],
    bodyColor: colors.onSurface,
    displayColor: colors.onSurface,
  );
  final buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(17));
  OutlineInputBorder inputBorder(BorderSide side) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: side,
      );

  return base.copyWith(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    splashFactory: InkRipple.splashFactory,
    applyElevationOverlayColor: false,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleSpacing: 8,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.55,
      ),
      systemOverlayStyle: _systemBars(dark),
    ),
    dividerColor: outline.color,
    textTheme: textTheme.copyWith(
      displayLarge: textTheme.displayLarge?.copyWith(
        fontWeight: FontWeight.w600,
        height: .98,
        letterSpacing: -1.45,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontSize: 33,
        fontWeight: FontWeight.w800,
        height: 1.14,
        letterSpacing: -1.35,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.7,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -.55,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
      ),
      bodyLarge: textTheme.bodyLarge?.copyWith(height: 1.38),
      bodyMedium: textTheme.bodyMedium?.copyWith(height: 1.35),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        disabledForegroundColor: colors.onSurfaceVariant,
        disabledBackgroundColor: colors.surfaceContainerHigh,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: buttonShape,
        animationDuration: _quickMotion,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outlineVariant),
        minimumSize: const Size(48, 48),
        shape: buttonShape,
        animationDuration: _quickMotion,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colors.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, thickness: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      dragHandleColor: colors.outline,
      dragHandleSize: const Size(32, 4),
      surfaceTintColor: Colors.transparent,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: colors.surface,
      selectedColor: colors.primary.withValues(alpha: .16),
      side: outline,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? colors.primary.withValues(alpha: .14)
                : colors.surface),
        side: WidgetStatePropertyAll(outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainer,
      labelStyle: TextStyle(color: colors.onSurfaceVariant),
      hintStyle: TextStyle(color: colors.onSurfaceVariant),
      prefixIconColor: colors.onSurfaceVariant,
      suffixIconColor: colors.onSurfaceVariant,
      border: inputBorder(outline),
      enabledBorder: inputBorder(BorderSide(color: colors.outline)),
      focusedBorder: inputBorder(BorderSide(color: colors.primary, width: 1.4)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.inverseSurface,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: buttonShape,
      contentTextStyle: TextStyle(
        color: colors.onInverseSurface,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

SystemUiOverlayStyle _systemBars(bool dark) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
    );

Color _accentFor(BuildContext context, Color color) {
  final scheme = Theme.of(context).colorScheme;
  if (color == _iris) return scheme.primary;
  final surface = scheme.surface.computeLuminance();
  for (var step = 0; step < 10; step++) {
    final candidate = Color.lerp(color, scheme.onSurface, step / 10)!;
    final luminance = candidate.computeLuminance();
    final contrast = (math.max(surface, luminance) + .05) /
        (math.min(surface, luminance) + .05);
    if (contrast >= 4.5) return candidate;
  }
  return scheme.onSurface;
}

Color _onAccent(Color background) =>
    background.computeLuminance() > .2 ? _navy : Colors.white;

RoundedRectangleBorder _panelShape(BuildContext context,
        {double radius = 22}) =>
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(
        color: Theme.of(context).colorScheme.outlineVariant,
      ),
    );

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.accent,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Color accent;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: .10), colors.surface),
            colors.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
      );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xFF1A1D38), Color(0xFF272B56), Color(0xFF515BA7)],
              stops: [0, .56, 1],
            ),
          ),
          child: CustomPaint(
            painter: const _CoverLines(),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class _CoverLines extends CustomPainter {
  const _CoverLines();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0x889DAEFF), Color(0x009DAEFF)],
        stops: [0, .73],
      ).createShader(Offset.zero & size);
    final center = Offset(size.width * 1.13, size.height * -.07);
    for (var index = 0; index < 11; index++) {
      canvas.drawCircle(center, size.height * .32 + index * 12, paint);
    }
  }

  @override
  bool shouldRepaint(_CoverLines oldDelegate) => false;
}

class _ThemeMistPainter extends CustomPainter {
  const _ThemeMistPainter(this.progress, this.dark);

  static const coverAt = .52;
  final double progress;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final origin = Offset(size.width * (dark ? .73 : .27), size.height * .24);
    final maxRadius = math.sqrt(
      math.pow(math.max(origin.dx, size.width - origin.dx), 2) +
          math.pow(size.height - origin.dy, 2),
    );
    final covered = progress >= coverAt;
    final spread = Curves.easeInOutCubic.transform(
      (progress / coverAt).clamp(0, 1),
    );
    final release = Curves.easeOutCubic.transform(
      ((progress - coverAt) / (1 - coverAt)).clamp(0, 1),
    );
    final opacity = covered ? 1 - release : math.min(1.0, progress / .12);
    final radius = maxRadius * (.04 + 1.63 * spread - .3 * release);
    final core = dark ? _navy : const Color(0xFFF2F3F9);
    final rim = dark ? const Color(0xFF41486F) : const Color(0xFFD8DCFF);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            core.withValues(alpha: opacity),
            core.withValues(alpha: opacity),
            rim.withValues(alpha: opacity * .67),
            rim.withValues(alpha: 0),
          ],
          stops: const [0, .63, .82, 1],
        ).createShader(Rect.fromCircle(center: origin, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_ThemeMistPainter oldDelegate) =>
      progress != oldDelegate.progress || dark != oldDelegate.dark;
}

class _CoinlyMark extends StatelessWidget {
  const _CoinlyMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _iris,
            borderRadius: BorderRadius.circular(size * .32),
          ),
          child: const CustomPaint(painter: _CoinlyMarkPainter()),
        ),
      );
}

class _CoinlyMarkPainter extends CustomPainter {
  const _CoinlyMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width;
    final ink = Paint()
      ..color = _navy
      ..strokeCap = StrokeCap.round
      ..strokeWidth = unit * .077;
    canvas.drawArc(
      Rect.fromCircle(
          center: Offset(unit * .49, unit * .5), radius: unit * .24),
      .57,
      5.12,
      false,
      ink..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(Offset(unit * .66, unit * .50), unit * .058,
        ink..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_CoinlyMarkPainter oldDelegate) => false;
}
