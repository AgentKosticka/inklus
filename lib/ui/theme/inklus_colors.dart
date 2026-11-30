// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Inklus's own colors that do not exist in [ColorScheme] (paper, desk, selection of strokes).
/// `context.inklus`.
///
/// That's a [ThemeExtension]: automatically changes between light and dark and interpolates with
/// the topic transitions.
@immutable
class InklusColors extends ThemeExtension<InklusColors> {
  const InklusColors({
    required this.paper,
    required this.ink,
    required this.desk,
    required this.toolbar,
    required this.floating,
    required this.popover,
    required this.modal,
    required this.scrimPopover,
    required this.scrimModal,
    required this.toolbarBorder,
    required this.selection,
    required this.danger,
    required this.success,
    required this.warning,
    required this.shadow,
  });

  /// Paper color. Always clear (also in dark mode: the contents are written in dark ink and the
  /// nighttime mode of writing is separate).
  final Color paper;

  /// Ink about [paper] (text of plates and paper-supported labels).
  final Color ink;

  /// Background around the sheet.
  final Color desk;

  /// The surfaces that stand off the page, from nearest the page to nearest the eye: the docked
  /// toolbar and panels, bars floating over the page, popovers and menus, dialogs and sheets.
  /// In the light theme they are the same white and the shadow and scrim tell them apart; in the
  /// dark theme, where a shadow hardly shows, each one is lighter than the one behind it.
  final Color toolbar;
  final Color floating;
  final Color popover;
  final Color modal;

  /// What dims the screen behind a popover (lightly: the page stays readable) and behind a dialog
  /// or sheet.
  final Color scrimPopover;
  final Color scrimModal;

  /// The hairline round every surface that stands off the page.
  final Color toolbarBorder;

  /// Highlights of selected strokes with the loop.
  final Color selection;

  final Color danger;
  final Color success;
  final Color warning;
  final Color shadow;

  static const light = InklusColors(
    paper: Color(0xFFFEFDF9),
    ink: Color(0xFF26231F),
    desk: Color(0xFFE4E1DA),
    toolbar: Color(0xFFFFFFFF),
    floating: Color(0xFFFFFFFF),
    popover: Color(0xFFFFFFFF),
    modal: Color(0xFFFFFFFF),
    scrimPopover: Color(0x1A000000),
    scrimModal: Color(0x52000000),
    toolbarBorder: Color(0x14000000),
    selection: Color(0xFF0D9488),
    danger: Color(0xFFDC2626),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    shadow: Color(0x1F000000),
  );

  static const dark = InklusColors(
    paper: Color(0xFFFEFDF9),
    ink: Color(0xFF26231F),
    desk: Color(0xFF16171A),
    toolbar: Color(0xFF232428),
    floating: Color(0xFF2B2C31),
    popover: Color(0xFF33353B),
    modal: Color(0xFF3B3D44),
    scrimPopover: Color(0x29000000),
    scrimModal: Color(0x7A000000),
    toolbarBorder: Color(0x1FFFFFFF),
    selection: Color(0xFF2DD4BF),
    danger: Color(0xFFF87171),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    shadow: Color(0x66000000),
  );

  @override
  InklusColors copyWith({
    Color? paper,
    Color? ink,
    Color? desk,
    Color? toolbar,
    Color? floating,
    Color? popover,
    Color? modal,
    Color? scrimPopover,
    Color? scrimModal,
    Color? toolbarBorder,
    Color? selection,
    Color? danger,
    Color? success,
    Color? warning,
    Color? shadow,
  }) =>
      InklusColors(
        paper: paper ?? this.paper,
        ink: ink ?? this.ink,
        desk: desk ?? this.desk,
        toolbar: toolbar ?? this.toolbar,
        floating: floating ?? this.floating,
        popover: popover ?? this.popover,
        modal: modal ?? this.modal,
        scrimPopover: scrimPopover ?? this.scrimPopover,
        scrimModal: scrimModal ?? this.scrimModal,
        toolbarBorder: toolbarBorder ?? this.toolbarBorder,
        selection: selection ?? this.selection,
        danger: danger ?? this.danger,
        success: success ?? this.success,
        warning: warning ?? this.warning,
        shadow: shadow ?? this.shadow,
      );

  @override
  InklusColors lerp(InklusColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return InklusColors(
      paper: c(paper, other.paper),
      ink: c(ink, other.ink),
      desk: c(desk, other.desk),
      toolbar: c(toolbar, other.toolbar),
      floating: c(floating, other.floating),
      popover: c(popover, other.popover),
      modal: c(modal, other.modal),
      scrimPopover: c(scrimPopover, other.scrimPopover),
      scrimModal: c(scrimModal, other.scrimModal),
      toolbarBorder: c(toolbarBorder, other.toolbarBorder),
      selection: c(selection, other.selection),
      danger: c(danger, other.danger),
      success: c(success, other.success),
      warning: c(warning, other.warning),
      shadow: c(shadow, other.shadow),
    );
  }
}

/// Acceso corto: `context.inklus.desk`, `context.colors.primary`,
/// `context.text.titleMedium`.
extension InklusThemeContext on BuildContext {
  InklusColors get inklus =>
      Theme.of(this).extension<InklusColors>() ??
      // No extension (e. g. MaterialApp Test): as a result of the light.
      (Theme.of(this).brightness == Brightness.dark
          ? InklusColors.dark
          : InklusColors.light);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// A shade with layers (contact + diffuse) of cards and gates: more natural than a single big
  /// shade.
  List<BoxShadow> get shadowSoft => [
        BoxShadow(color: inklus.shadow, blurRadius: 3, offset: const Offset(0, 1)),
        BoxShadow(color: inklus.shadow, blurRadius: 16, offset: const Offset(0, 6)),
      ];

  /// The outline of a surface that stands off the page: round corners and a hairline that, in
  /// the dark theme, reads as light catching its edge.
  ShapeBorder surfaceShape([BorderRadius radius = Radii.xlAll]) => RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: inklus.toolbarBorder),
      );

  /// Shortshade for small floating buttons.
  List<BoxShadow> get shadowRaised =>
      [BoxShadow(color: inklus.shadow, blurRadius: 4, offset: const Offset(0, 1))];
}
