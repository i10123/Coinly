part of '../main.dart';

Duration _motionDuration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

ThemeData _coinlyTheme(bool dark) {
  final base = dark ? ThemeData.dark() : ThemeData.light();
  final background = dark ? _navy : const Color(0xFFF5F1E9);
  final colors = base.colorScheme.copyWith(
    primary: dark ? _amber : const Color(0xFF795311),
    onPrimary: dark ? _navy : Colors.white,
    secondary: dark ? _mint : const Color(0xFF176B58),
    surface: dark ? _surface : Colors.white,
    surfaceContainerLow:
        dark ? const Color(0xFF141B26) : const Color(0xFFFAF8F3),
    surfaceContainerHighest: dark ? _surfaceHigh : const Color(0xFFF2F4F7),
    onSurface: dark ? _ink : const Color(0xFF20242C),
    onSurfaceVariant: dark ? _muted : const Color(0xFF565C68),
    outline: dark ? const Color(0xFF6D788A) : const Color(0xFF787E89),
    outlineVariant: dark ? const Color(0xFF3B4657) : const Color(0xFFD8DCE2),
  );
  final outline =
      BorderSide(color: colors.outlineVariant.withValues(alpha: .5));
  final textTheme = base.textTheme.apply(
    fontFamily: 'sans-serif',
    fontFamilyFallback: const ['nbrb'],
    bodyColor: colors.onSurface,
    displayColor: colors.onSurface,
  );
  final buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(13));
  OutlineInputBorder inputBorder(BorderSide side) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: side,
      );

  return base.copyWith(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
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
        fontWeight: FontWeight.w700,
        height: 1.08,
        letterSpacing: -1.05,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -.55,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
      ),
      bodyLarge: textTheme.bodyLarge?.copyWith(letterSpacing: .1, height: 1.4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
      fillColor: colors.surfaceContainerLow,
      labelStyle: TextStyle(color: colors.onSurfaceVariant),
      hintStyle: TextStyle(color: colors.onSurfaceVariant),
      prefixIconColor: colors.onSurfaceVariant,
      suffixIconColor: colors.onSurfaceVariant,
      border: inputBorder(outline),
      enabledBorder: inputBorder(BorderSide(color: colors.outlineVariant)),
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
        {double radius = 20}) =>
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(
        color:
            Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .5),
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
    final surface = Theme.of(context).colorScheme.surface;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: .16), surface),
            surface
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: .25)),
      ),
      child: child,
    );
  }
}
