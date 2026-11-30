// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';

/// Inklus's design Tokens: ** the only source ** of space, radios, durations and sizes. Do not
/// write magic numbers on widgets: if a value lacks, it's added here with a name that explain his
/// intention.
///
/// 4 px (Material 3) base scale.
abstract final class Spacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Corner radios.
abstract final class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;

  /// Pig (chips, indicators).
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
}

/// Animation sessions (short: an app is a tool, and not a show). (lt's not called a `Durations` so
/// as to avoid fracking with the material class.)
abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
}

/// Interface sizes.
abstract final class Sizes {
  /// Minimum touch target (Material / WCAG): 48 dp.
  static const double minTouch = 48;

  /// Stop from the top bar of the editor.
  static const double editorToolbar = 56;

  /// Standard tool icon.
  static const double toolIcon = 24;

  /// Color sample with pallet (with toctile area of [minTouch]).
  static const double swatch = 32;

  /// Wide from the padelight.
  static const double pagesPanel = 200;

  /// Maximum width of tool povers.
  static const double popoverWidth = 340;

  /// Maximum width of list (library) content on very broad screens.
  static const double contentMaxWidth = 1400;
}

/// The shadows of the board and cover layers come from `context.shadowSoft` /
/// `context.shadowRaised`.
abstract final class Elevations {
  /// Barra or chip supported onto the canvas.
  static const double raised = 2;

  /// Control that float about the content (format bar).
  static const double floating = 3;

  /// Action bars (selection, text editing).
  static const double bar = 6;

  /// Popovers and menus anchored.
  static const double popover = 8;
}

/// The cutting points with an adaptable design.
abstract final class Breakpoints {
  /// Below: phone (compact bar with scrolling).
  static const double compact = 600;

  /// Above: pitted tablet / desk (all visible).
  static const double expanded = 1000;
}
