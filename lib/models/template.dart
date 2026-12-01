// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Color, Rect, Size;

/// The pattern on a page. How far the page goes is a separate choice, [PageExtent].
///
/// [sheet] is a blank sheet of fixed size, kept for notes made before the extent could be
/// chosen. [custom] is the user's own image. [cornell], [weekly], [monthly], [todo] and
/// [storyboard] are sheets with a layout of their own.
enum TemplateType {
  blank, sheet, ruled, grid, custom, music, planner, habit, dots,
  cornell, weekly, monthly, todo, storyboard, millimeter,

  /// A honeycomb of hexagons, for chemistry and for maps.
  hex,
}

/// How far a page goes. Any pattern that fills an area can have any extent.
enum PageExtent {
  /// One sheet of fixed size (A4 unless another size is set).
  sheet,

  /// As wide as a sheet and as long as is written: it grows downwards.
  tall,

  /// As high as a sheet and as wide as is written: it grows to the right.
  wide,

  /// Without edges in any direction.
  infinite,
}

/// Sheets with their own structure, always of fixed size.
const kStructuredTemplates = {
  TemplateType.cornell,
  TemplateType.weekly,
  TemplateType.monthly,
  TemplateType.todo,
  TemplateType.storyboard,
};

TemplateType templateTypeFromName(String name) => TemplateType.values
    .firstWhere((t) => t.name == name, orElse: () => TemplateType.blank);

/// The background of a page: a pattern ([type]) and how far the page goes ([extent]).
///
/// Lengths are in world units, one logical pixel at 100 % zoom. A sheet of A4 is 1191 × 1684.
class PageTemplate {
  final TemplateType type;

  /// Colour of the lines of the pattern.
  final int lineColorValue;

  /// Distance between lines, or the size of a cell.
  final double spacing;

  /// Path of the image of a [TemplateType.custom] template (a copy kept by the app).
  final String? imagePath;

  /// The older way of saying the page is infinite, from before [extent] could be chosen. It
  /// decides the extent only where none was chosen.
  final bool infiniteFill;

  /// Size of the sheet where it is not A4: that of the user's image, or a chosen paper size.
  final double? customWidth;
  final double? customHeight;

  /// The extent chosen for the page, or null for a template from before extents could be
  /// chosen, whose extent follows from its type and [infiniteFill].
  final PageExtent? _extent;

  /// How long a page that grows has become, along the direction it grows in.
  final double scrollLength;

  /// [scroll] is the older way of saying `extent: PageExtent.tall`.
  const PageTemplate({
    this.type = TemplateType.blank,
    this.lineColorValue = 0xFF9DB6D9,
    this.spacing = 52,
    this.imagePath,
    this.infiniteFill = false,
    this.customWidth,
    this.customHeight,
    PageExtent? extent,
    bool scroll = false,
    this.scrollLength = sheetHeight,
  }) : _extent = extent ?? (scroll ? PageExtent.tall : null);

  Color get lineColor => Color(lineColorValue);

  /// Size of a sheet of A4.
  static const double sheetWidth = 1191;
  static const double sheetHeight = 1684;

  /// Size of this template's sheet: its own where one is set, otherwise A4.
  Size get sheetSize => Size(customWidth ?? sheetWidth, customHeight ?? sheetHeight);

  /// The extents a page with the pattern [type] can have: a sheet with its own layout is one
  /// sheet, an image is a sheet or fills everything, anything else can be anything.
  static Set<PageExtent> extentsFor(TemplateType type) {
    if (type == TemplateType.sheet || kStructuredTemplates.contains(type)) {
      return const {PageExtent.sheet};
    }
    if (type == TemplateType.custom) return const {PageExtent.sheet, PageExtent.infinite};
    return PageExtent.values.toSet();
  }

  /// How far the page goes.
  PageExtent get extent {
    final allowed = extentsFor(type);
    if (allowed.length == 1) return allowed.first;
    final chosen = _extent;
    if (chosen != null && allowed.contains(chosen)) return chosen;
    // Before extents could be chosen: blank, staff and habit pages were always infinite, the
    // other patterns a sheet unless set to fill.
    final always =
        type == TemplateType.blank || type == TemplateType.music || type == TemplateType.habit;
    return always || infiniteFill ? PageExtent.infinite : PageExtent.sheet;
  }

  /// The page grows as its end is reached ([PageExtent.tall] or [PageExtent.wide]).
  bool get scroll => extent == PageExtent.tall || extent == PageExtent.wide;

  /// The page is one sheet of fixed size.
  bool get isFinite => extent == PageExtent.sheet;

  /// The paper of a page that grows, or null for any other. Its top left corner is where that
  /// of a sheet of A4 would be; everything on it keeps its place while it grows.
  Rect? get strip => switch (extent) {
    PageExtent.tall => Rect.fromLTWH(-sheetWidth / 2, -sheetHeight / 2, sheetWidth, scrollLength),
    PageExtent.wide => Rect.fromLTWH(-sheetWidth / 2, -sheetHeight / 2, scrollLength, sheetHeight),
    _ => null,
  };

  /// This template with the extent [to], where its pattern allows that; otherwise unchanged.
  PageTemplate withExtent(PageExtent to) {
    if (!extentsFor(type).contains(to) || to == extent) return this;
    return copyWith(
      extent: to,
      infiniteFill: to != PageExtent.sheet,
      // A page that starts to grow starts as one sheet.
      scrollLength: to == PageExtent.wide ? sheetWidth : sheetHeight,
    );
  }

  /// This template with the pattern [to], keeping the extent where the new pattern allows it.
  PageTemplate withType(TemplateType to) {
    final allowed = extentsFor(to);
    final keep = allowed.contains(extent) ? extent : allowed.first;
    return PageTemplate(
      type: to,
      lineColorValue: lineColorValue,
      spacing: spacing,
      imagePath: to == TemplateType.custom ? imagePath : null,
      customWidth: customWidth,
      customHeight: customHeight,
      infiniteFill: keep != PageExtent.sheet,
      extent: keep,
      scrollLength: keep == extent ? scrollLength : sheetHeight,
    );
  }

  /// Whether the infinite fill applies when a stored template does not say.
  static bool _shouldBeInfiniteByDefault(TemplateType type) =>
      type == TemplateType.blank || type == TemplateType.music ||
      type == TemplateType.habit || type == TemplateType.ruled ||
      type == TemplateType.grid || type == TemplateType.dots ||
      type == TemplateType.planner || type == TemplateType.millimeter ||
      type == TemplateType.hex;

  PageTemplate copyWith({
    TemplateType? type,
    int? lineColorValue,
    double? spacing,
    String? imagePath,
    bool? infiniteFill,
    double? customWidth,
    double? customHeight,
    PageExtent? extent,
    double? scrollLength,
  }) =>
      PageTemplate(
        type: type ?? this.type,
        lineColorValue: lineColorValue ?? this.lineColorValue,
        spacing: spacing ?? this.spacing,
        imagePath: imagePath ?? this.imagePath,
        infiniteFill: infiniteFill ?? this.infiniteFill,
        customWidth: customWidth ?? this.customWidth,
        customHeight: customHeight ?? this.customHeight,
        extent: extent ?? _extent,
        scrollLength: scrollLength ?? this.scrollLength,
      );

  factory PageTemplate.fromJson(Map<String, dynamic> json) {
    final type = templateTypeFromName(json['type'] as String? ?? 'blank');
    return PageTemplate(
      type: type,
      lineColorValue: (json['lineColor'] as num?)?.toInt() ?? 0xFF9DB6D9,
      spacing: (json['spacing'] as num?)?.toDouble() ?? 52,
      imagePath: json['imagePath'] as String?,
      infiniteFill: switch (json['infiniteFill']) {
        final bool v => v,
        _ => _shouldBeInfiniteByDefault(type),
      },
      customWidth: (json['customW'] as num?)?.toDouble(),
      customHeight: (json['customH'] as num?)?.toDouble(),
      extent: _extentFrom(json, type),
      scrollLength: switch (json['scrollLen']) {
        final num v when v.isFinite => v.toDouble().clamp(sheetWidth, sheetHeight * 400),
        _ => sheetHeight,
      },
    );
  }

  /// The extent a stored template says it has, if it says so and its pattern allows it.
  static PageExtent? _extentFrom(Map<String, dynamic> json, TemplateType type) {
    final allowed = extentsFor(type);
    final named = PageExtent.values.where((e) => e.name == json['extent']).firstOrNull;
    if (named != null && allowed.contains(named)) return named;
    // Written by a version that only knew the long page.
    if (json['scroll'] == true && allowed.contains(PageExtent.tall)) return PageExtent.tall;
    return null;
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'lineColor': lineColorValue,
        'spacing': spacing,
        'imagePath': imagePath,
        // Older versions read this and 'scroll': to them a page that grows sideways is infinite.
        'infiniteFill': _extent == null ? infiniteFill : extent != PageExtent.sheet,
        if (_extent != null) 'extent': extent.name,
        if (customWidth != null) 'customW': customWidth,
        if (customHeight != null) 'customH': customHeight,
        if (extent == PageExtent.tall) 'scroll': true,
        if (scroll) 'scrollLen': scrollLength,
      };
}
