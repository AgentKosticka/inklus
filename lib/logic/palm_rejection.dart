// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/gestures.dart';

/// The entry policy of the canvas: decides what points can be drawn.
///
/// 1. Stylus / Stylus / Mouse's gum always draw. 2. A touch is ruled out if there's a ** supported
/// *, ** floating close **
///    (lover, S-Pen / Apple Pencil report at ~ 1 cm) or up very recently: the palm usually plays
///    just before / after the pounding.
/// 3. A touch with a large contact area is a palm (if device
///    report `radiusMajor`Many report 0 and are currently currently missing).
///
/// It's a pure class (without widgets) so we can have a test.
class PalmRejection {
  PalmRejection({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;

  /// After lifting his pencil, his touches are ignored during this time.
  static const stylusGrace = Duration(milliseconds: 400);

  /// A holer keeps "pencil close" during this time from the last event.
  static const hoverGrace = Duration(milliseconds: 350);

  /// Radio (px logical) from which a contact is considered palm.
  static const palmRadius = 28.0;

  final Set<int> _stylusPointers = {};
  DateTime? _lastStylusActivity;

  static bool isStylusKind(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.stylus || kind == PointerDeviceKind.invertedStylus;

  /// There's a pencil up right now.
  bool get stylusDown => _stylusPointers.isNotEmpty;

  /// A pencil's been put up, floating close or just up.
  bool get stylusNearby {
    if (stylusDown) return true;
    final last = _lastStylusActivity;
    return last != null && _now().difference(last) < stylusGrace;
  }

  /// Plastic supported or lifted less than [stylusGrace] (without a hover).
  bool get _stylusRecentlyDown {
    if (stylusDown) return true;
    final up = _lastStylusUp;
    return up != null && _now().difference(up) < stylusGrace;
  }

  DateTime? _lastStylusUp;

  void stylusDownEvent(int pointer) {
    _stylusPointers.add(pointer);
    _lastStylusActivity = _now();
  }

  void stylusUpEvent(int pointer) {
    _stylusPointers.remove(pointer);
    _lastStylusActivity = _lastStylusUp = _now();
  }

  /// The pointer [pointer] was taken away by the system (a menu opened under it). Such an event
  /// does not say what kind of pointer it was, so the pen is recognised by its number: without
  /// this a pen whose press opened a menu would count as resting on the page for good, and no
  /// finger would be let through again.
  void pointerCancelled(int pointer) {
    if (_stylusPointers.contains(pointer)) stylusUpEvent(pointer);
  }

  /// Hover from the pencil (without touching). Expand the "pencil window close."
  void stylusHoverEvent() {
    // It's saved as a "future" activity for the window to last hoverGrace.
    _lastStylusActivity = _now().subtract(stylusGrace - hoverGrace);
  }

  /// true if a finger touch should be completely ignored.
  ///
  /// [hoverBlocks] = false: The floating pencil does not block the finger (only supported or newly
  /// lifted). It is used when the finger only scatters: some pencils (e.g. TCL T-Pen) report lover
  /// from far and without pause and blocked displacement and zoom (# 11).
  bool rejectTouch({double radiusMajor = 0, bool hoverBlocks = true}) {
    if (hoverBlocks ? stylusNearby : _stylusRecentlyDown) return true;
    if (radiusMajor > palmRadius) return true;
    return false;
  }

  /// Clean the status (e.g. by losing the light light light).
  void reset() {
    _stylusPointers.clear();
    _lastStylusActivity = _lastStylusUp = null;
  }
}
