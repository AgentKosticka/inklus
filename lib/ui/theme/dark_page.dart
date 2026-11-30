// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark page: every colour keeps its hue and vividness and has its lightness turned round, so
/// black ink is drawn white, white paper black, and a pure red stays that red.
///
/// It only changes how a page is shown. Stored colours, exports and shared files stay as written.
///
/// The exact form runs as a fragment shader (`assets/shaders/dark_page.frag`) and is its own
/// inverse; [darkInk] is the same arithmetic for a single colour. Where shader filters are not
/// available (the Skia backend), [kDarkPageFilter], a colour matrix that does nearly the same,
/// stands in.
const ColorFilter kDarkPageFilter = ColorFilter.matrix(<double>[
  0.488, -1.216, -0.122, 0, 247, //
  -0.362, -0.366, -0.122, 0, 247, //
  -0.362, -1.216, 0.728, 0, 247, //
  0, 0, 0, 1, 0, //
]);

/// Undoes [kDarkPageFilter]: a picture drawn through it and then shown on a dark page comes out
/// in its own colours (the most vivid ones, which the matrix pushes off the scale, come out
/// slightly muted).
const ColorFilter kDarkPageUndoFilter = ColorFilter.matrix(<double>[
  0.67543, -1.68304, -0.16886, 0, 290.588, //
  -0.50104, -0.50657, -0.16886, 0, 290.588, //
  -0.50104, -1.68304, 1.00761, 0, 290.588, //
  0, 0, 0, 1, 0, //
]);

/// The cache key of the copy of the picture at [path] that a dark page shows in its own colours.
String darkImageKey(String path) => '$path\u0000dark';

/// [darkInk] applied to every pixel of [rgba] (premultiplied RGBA, four bytes a pixel), in place.
/// The dark page turns each pixel round a second time, which gives the picture back as it was.
Uint8List darkInkPixels(Uint8List rgba) {
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    final a = rgba[i + 3];
    if (a == 0) continue;
    var r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
    if (a != 255) {
      r = (r * 255 ~/ a).clamp(0, 255);
      g = (g * 255 ~/ a).clamp(0, 255);
      b = (b * 255 ~/ a).clamp(0, 255);
    }
    final hi = r > g ? (r > b ? r : b) : (g > b ? g : b);
    final lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
    final shift = 255 - hi - lo;
    r += shift;
    g += shift;
    b += shift;
    if (a != 255) {
      r = r * a ~/ 255;
      g = g * a ~/ 255;
      b = b * a ~/ 255;
    }
    rgba[i] = r;
    rgba[i + 1] = g;
    rgba[i + 2] = b;
  }
  return rgba;
}

/// [color] with its lightness turned round and its hue and vividness kept: all three channels
/// move by the same amount, 255 - (highest + lowest). Applying it twice returns the original, and
/// no colour falls outside what a screen can show.
Color darkInk(Color color) {
  final r = (color.r * 255).round(), g = (color.g * 255).round(), b = (color.b * 255).round();
  final hi = r > g ? (r > b ? r : b) : (g > b ? g : b);
  final lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
  final shift = 255 - hi - lo;
  return Color.fromARGB((color.a * 255).round(), r + shift, g + shift, b + shift);
}

const _m = [
  [0.488, -1.216, -0.122],
  [-0.362, -0.366, -0.122],
  [-0.362, -1.216, 0.728],
];
const _offset = 247.0;

/// The colour a dark page shows for ink stored as [stored].
Color darkPageShows(Color stored) {
  if (DarkPage.exact) return darkInk(stored);
  final c = [stored.r * 255, stored.g * 255, stored.b * 255];
  int channel(List<double> row) =>
      (row[0] * c[0] + row[1] * c[1] + row[2] * c[2] + _offset).round().clamp(0, 255);
  return Color.fromARGB((stored.a * 255).round(), channel(_m[0]), channel(_m[1]), channel(_m[2]));
}

/// The ink to store so that a dark page shows [shown]. With the exact filter every colour has
/// one; with the matrix fallback the most vivid colours get the nearest the page can show.
Color darkPageStores(Color shown) {
  if (DarkPage.exact) return darkInk(shown);
  final want = [shown.r * 255, shown.g * 255, shown.b * 255];
  double det(List<List<double>> a) =>
      a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) -
      a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) +
      a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]);
  final whole = det(_m);
  final ink = [
    for (var column = 0; column < 3; column++)
      det([
            for (var r = 0; r < 3; r++)
              [for (var k = 0; k < 3; k++) k == column ? want[r] - _offset : _m[r][k]],
          ]) /
          whole,
  ];
  final real = ink.every((c) => c > -0.5 && c < 255.5);
  for (var k = 0; k < 3; k++) {
    ink[k] = ink[k].clamp(0.0, 255.0);
  }
  for (var step = 0; !real && step < 600; step++) {
    final miss = [
      for (var r = 0; r < 3; r++)
        _m[r][0] * ink[0] + _m[r][1] * ink[1] + _m[r][2] * ink[2] + _offset - want[r],
    ];
    for (var k = 0; k < 3; k++) {
      final slope = _m[0][k] * miss[0] + _m[1][k] * miss[1] + _m[2][k] * miss[2];
      ink[k] = (ink[k] - 0.3 * slope).clamp(0.0, 255.0);
    }
  }
  return Color.fromARGB(
    (shown.a * 255).round(),
    ink[0].round(),
    ink[1].round(),
    ink[2].round(),
  );
}

/// Whether pages are shown dark. They follow the app theme (dark theme, dark page) unless the user
/// picked the opposite from the editor menu; picking what the theme does anyway goes back to
/// following it.
abstract final class DarkPage {
  static const _pref = 'night_writing_mode';

  /// The user's explicit choice, or null to follow the theme.
  static final ValueNotifier<bool?> choice = ValueNotifier(null);

  /// The exact dark-page shader, once loaded and only where the renderer can use it as a filter.
  static ui.FragmentProgram? program;

  static final ValueNotifier<bool> ready = ValueNotifier(false);
  static bool get exact => program != null;

  static Future<void> load() async {
    try {
      if (ui.ImageFilter.isShaderFilterSupported) {
        program = await ui.FragmentProgram.fromAsset('assets/shaders/dark_page.frag');
        ready.value = true;
      }
    } catch (e) {
      debugPrint('DarkPage: exact filter unavailable, using the colour matrix: $e');
    }
    try {
      choice.value = (await SharedPreferences.getInstance()).getBool(_pref);
    } catch (_) {}
  }

  static bool of(BuildContext context) =>
      choice.value ?? Theme.of(context).brightness == Brightness.dark;

  static Future<void> toggle(BuildContext context) async {
    final themed = Theme.of(context).brightness == Brightness.dark;
    final next = !of(context);
    choice.value = next == themed ? null : next;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = choice.value;
      if (value == null) {
        await prefs.remove(_pref);
      } else {
        await prefs.setBool(_pref, value);
      }
    } catch (_) {}
  }
}

/// Shows [child] (a page thumbnail, a colour swatch) the way the editor shows the page itself.
class DarkPageFilter extends StatelessWidget {
  const DarkPageFilter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool?>(
    valueListenable: DarkPage.choice,
    child: child,
    builder: (context, _, child) => DarkPageLayer(dark: DarkPage.of(context), child: child!),
  );
}

/// Draws [child] as a dark page does when [dark] is set: through the exact shader where the
/// renderer supports it, otherwise through the colour matrix.
class DarkPageLayer extends StatefulWidget {
  const DarkPageLayer({super.key, required this.dark, required this.child});

  final bool dark;
  final Widget child;

  @override
  State<DarkPageLayer> createState() => _DarkPageLayerState();
}

class _DarkPageLayerState extends State<DarkPageLayer> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    DarkPage.ready.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    DarkPage.ready.removeListener(_changed);
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.dark) return widget.child;
    if (DarkPage.exact) {
      // Each layer has its own shader object: the engine binds the layer's size and texture to it.
      final shader = _shader ??= DarkPage.program!.fragmentShader();
      return ImageFiltered(imageFilter: ui.ImageFilter.shader(shader), child: widget.child);
    }
    return ColorFiltered(colorFilter: kDarkPageFilter, child: widget.child);
  }
}
