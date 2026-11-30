// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'inklus_colors.dart';
import 'tokens.dart';

/// Building up [ThemeData] from Inklus (light and dark).
///
/// The rules: - All interface color comes from `Theme.of(context).colorScheme` or
///   [InklusColors] (`context.inklus`). No `Colors.white`/`Color(0x…)` Loose them in widgets.
/// - The tipographic scale is designed for tablet (nothing under
///   12 pt; usual interface text 14 been 16 pt).
/// - The components (dialogues, sheets, snackbars, leaders) are set up
///   here once, but not on every screen.
abstract final class AppTheme {
  /// Color of brand (ink blue).
  static const Color seed = Color(0xFF3B6FF6);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final extra = isDark ? InklusColors.dark : InklusColors.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      // Fidelity: respects the tone of the mark (tonalSpot ).
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      // Warm tires (paper) clear and dark graphite.
      surface: isDark ? const Color(0xFF1B1C1F) : const Color(0xFFF7F5F0),
    ).copyWith(error: extra.danger);

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [extra],
    );

    final text = _textTheme(base.textTheme, scheme);

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: Radii.lgAll),
      ),
      // Dialogs and sheets are the nearest surfaces: the deepest shadow, the lightest surface
      // in the dark theme, and the screen behind them dimmed.
      dialogTheme: DialogThemeData(
        backgroundColor: extra.modal,
        surfaceTintColor: Colors.transparent,
        elevation: Elevations.modal,
        shadowColor: extra.shadow,
        barrierColor: extra.scrimModal,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.xlAll,
          side: BorderSide(color: extra.toolbarBorder),
        ),
        titleTextStyle: text.titleLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: extra.modal,
        modalBackgroundColor: extra.modal,
        surfaceTintColor: Colors.transparent,
        elevation: Elevations.modal,
        modalElevation: Elevations.modal,
        shadowColor: extra.shadow,
        modalBarrierColor: extra.scrimModal,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: extra.modal,
        surfaceTintColor: Colors.transparent,
        elevation: Elevations.modal,
        shadowColor: extra.shadow,
        shape: const RoundedRectangleBorder(borderRadius: Radii.xlAll),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: extra.modal,
        elevation: Elevations.modal,
        shape: const RoundedRectangleBorder(borderRadius: Radii.xlAll),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: Radii.mdAll),
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        actionTextColor: scheme.inversePrimary,
        width: 520,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        textStyle: text.labelMedium?.copyWith(color: scheme.onInverseSurface),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: Radii.smAll,
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        border: const OutlineInputBorder(
          borderRadius: Radii.mdAll,
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.md,
        ),
      ),
      // Menus sit with the popovers, one step above the bars they open from.
      popupMenuTheme: PopupMenuThemeData(
        color: extra.popover,
        surfaceTintColor: Colors.transparent,
        elevation: Elevations.popover,
        shadowColor: extra.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.lgAll,
          side: BorderSide(color: extra.toolbarBorder),
        ),
        textStyle: text.bodyLarge,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(extra.popover),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(Elevations.popover),
          shadowColor: WidgetStatePropertyAll(extra.shadow),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: Radii.lgAll,
              side: BorderSide(color: extra.toolbarBorder),
            ),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        labelStyle: text.labelLarge,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(Sizes.minTouch),
          shape: const RoundedRectangleBorder(borderRadius: Radii.mdAll),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        shape: const RoundedRectangleBorder(borderRadius: Radii.lgAll),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          // iOS/macOS: native transition by default.
        },
      ),
    );
  }

  /// The tipographic scale for tablet: same M3 roles, minimum legible sizes and somewhat more tipsy
  /// weights.
  static TextTheme _textTheme(TextTheme base, ColorScheme scheme) {
    TextStyle? t(TextStyle? s, double size, FontWeight w, {double? height}) =>
        s?.copyWith(fontSize: size, fontWeight: w, height: height, color: scheme.onSurface);
    return base.copyWith(
      displaySmall: t(base.displaySmall, 34, FontWeight.w600),
      headlineMedium: t(base.headlineMedium, 28, FontWeight.w600),
      headlineSmall: t(base.headlineSmall, 24, FontWeight.w600),
      titleLarge: t(base.titleLarge, 20, FontWeight.w600),
      titleMedium: t(base.titleMedium, 16, FontWeight.w600),
      titleSmall: t(base.titleSmall, 14, FontWeight.w600),
      bodyLarge: t(base.bodyLarge, 16, FontWeight.w400, height: 1.4),
      bodyMedium: t(base.bodyMedium, 14, FontWeight.w400, height: 1.4),
      bodySmall: base.bodySmall?.copyWith(
          fontSize: 12.5, color: scheme.onSurfaceVariant),
      labelLarge: t(base.labelLarge, 14, FontWeight.w600),
      labelMedium: t(base.labelMedium, 12.5, FontWeight.w600),
      labelSmall: base.labelSmall?.copyWith(
          fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
    );
  }
}
