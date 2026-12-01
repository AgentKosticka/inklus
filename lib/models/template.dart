// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Color, Rect, Size;

/// A type of background template of a page.
///
/// - [blank]: Infinite blank canvas (lengthens while writing). - [sheet]: regular sheet with a
/// fixed size (A4 paper) as currently market. [ruled]: notebooks, endless. [grid]: an infinite
/// notebook with an infinite grid. [custom]: user template (device uploading).
///   used as a fixed sheet or as an infinite fill (repeated as a write).
///
/// Fitted sheets ([cornell], [weekly], [monthly], [todo], [storyboard]) are Fitted-sized LEVEL
/// [millimeter] That's an infinite millimetric paper.
enum TemplateType {
  blank, sheet, ruled, grid, custom, music, planner, habit, dots,
  cornell, weekly, monthly, todo, storyboard, millimeter,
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

/// Configure a bottom template of a page.
///
/// The values are in "world" units (1 unit) and 1 logical pixel to zoom 100%. A sheet A4 to ~ 144
/// dpi are 1191 × 1684.
class PageTemplate {
  final TemplateType type;

  /// Color of the lines (stripes / grid) or of the frame of the sheet.
  final int lineColorValue;

  /// Separation between stripes or cell size from grid.
  final double spacing;

  /// Local path (copies of the app) of the image for templates [custom].
  final String? imagePath;

  /// Section 3 [custom]: true = the image is repeated infinitely (filled) and false = the image
  /// acts as a fixed-size sheet.
  final bool infiniteFill;

  /// Section 3 [custom] with [infiniteFill] = false: leaf size in world units (by default, pixels
  /// dimensions of the uploaded image).
  final double? customWidth;
  final double? customHeight;

  /// A long page: as wide as a sheet of A4 and [scrollLength] long, which grows as its end is
  /// reached. Its top is where the top of a sheet would be; everything on it keeps its place
  /// while it grows.
  final bool scroll;
  final double scrollLength;

  /// The paper of a long page, or null for any other template.
  Rect? get strip => scroll
      ? Rect.fromLTWH(-sheetWidth / 2, -sheetHeight / 2, sheetWidth, scrollLength)
      : null;

  const PageTemplate({
    this.type = TemplateType.blank,
    this.lineColorValue = 0xFF9DB6D9,
    this.spacing = 52,
    this.imagePath,
    this.infiniteFill = false,
    this.customWidth,
    this.customHeight,
    this.scroll = false,
    this.scrollLength = sheetHeight,
  });

  Color get lineColor => Color(lineColorValue);

  /// Loan size when template is finite ([sheet] or [custom] without fill). [custom] It's
  /// adjusted to run as a result of the image's dimensions.
  static const double sheetWidth = 1191;
  static const double sheetHeight = 1684;

  /// If the template type should be infinite when infiniteFill It's not explicitly established
  /// (that's to say, the field doesn't come with JSON saved). B6: ruled / grid / dots / planner are
  /// infinity by default and the user can turn them finite from the picker (check box "Infinite
  /// Pipe").
  static bool _shouldBeInfiniteByDefault(TemplateType type) =>
      type == TemplateType.blank || type == TemplateType.music ||
      type == TemplateType.habit || type == TemplateType.ruled ||
      type == TemplateType.grid || type == TemplateType.dots ||
      type == TemplateType.planner || type == TemplateType.millimeter;

  /// Effective sheet size of this template. [customWidth]/[customHeight] if they are (own image,
  /// PDF page or A4 preset / Letter / B5 chosen from the selector), if they are) and if they are,
  /// A4.
  Size get sheetSize =>
      Size(customWidth ?? sheetWidth, customHeight ?? sheetHeight);

  /// Types whose infinity / finite mode can be changed to select.
  static bool supportsInfiniteToggle(TemplateType type) =>
      type != TemplateType.blank &&
      type != TemplateType.sheet &&
      type != TemplateType.music &&
      type != TemplateType.habit &&
      !kStructuredTemplates.contains(type);

  /// If the template is finite (fixed-size sheet). B6: ruled / grid / dotes / planner are infinite
  /// by default. The user can turn them finite from the picker (check box "Infinite Pig"). Sheet is
  /// always finite. Blank / music / haven are always infinite.
  bool get isFinite => !scroll && (type == TemplateType.sheet ||
      kStructuredTemplates.contains(type) ||
      (type != TemplateType.blank && type != TemplateType.music &&
       type != TemplateType.habit && !infiniteFill));

  /// Types that can be a long page: the ones that fill any area.
  static bool supportsScroll(TemplateType type) =>
      type != TemplateType.sheet && type != TemplateType.custom && !kStructuredTemplates.contains(type);

  PageTemplate copyWith({
    TemplateType? type,
    int? lineColorValue,
    double? spacing,
    String? imagePath,
    bool? infiniteFill,
    double? customWidth,
    double? customHeight,
    bool? scroll,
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
        scroll: scroll ?? this.scroll,
        scrollLength: scrollLength ?? this.scrollLength,
      );

  factory PageTemplate.fromJson(Map<String, dynamic> json) {
        final type = templateTypeFromName(json['type'] as String? ?? 'blank');
        // B6: if the field infiniteFill It's not JSON (old temptates), we use the proper default
        // for the type.
        final hasInfiniteFill = json.containsKey('infiniteFill');
        final infiniteFill = hasInfiniteFill
            ? json['infiniteFill'] as bool
            : _shouldBeInfiniteByDefault(type);
        return PageTemplate(
          type: type,
          lineColorValue: (json['lineColor'] as num?)?.toInt() ?? 0xFF9DB6D9,
          spacing: (json['spacing'] as num?)?.toDouble() ?? 52,
          imagePath: json['imagePath'] as String?,
          infiniteFill: infiniteFill,
          customWidth: (json['customW'] as num?)?.toDouble(),
          customHeight: (json['customH'] as num?)?.toDouble(),
          scroll: json['scroll'] == true && supportsScroll(type),
          scrollLength: switch (json['scrollLen']) {
            final num v when v.isFinite => v.toDouble().clamp(sheetHeight, sheetHeight * 400),
            _ => sheetHeight,
          },
        );
      }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'lineColor': lineColorValue,
        'spacing': spacing,
        'imagePath': imagePath,
        'infiniteFill': infiniteFill,
        if (customWidth != null) 'customW': customWidth,
        if (customHeight != null) 'customH': customHeight,
        if (scroll) 'scroll': true,
        if (scroll) 'scrollLen': scrollLength,
      };
}
