// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import 'text_layout.dart';

/// Formatting a section of a box text. `null` = inherits that of the box.
///
/// The sections are put into order and without overlap (see [applyRunStyle]).
class TextRun {
  const TextRun(
    this.start,
    this.end, {
    this.bold,
    this.italic,
    this.underline,
    this.strike,
    this.color,
    this.highlight,
    this.font,
  });

  /// Range `[start, end)` in UTF-16 (as `TextSelection`).
  final int start;
  final int end;
  final bool? bold;
  final bool? italic;
  final bool? underline;
  final bool? strike;

  /// text color (ARGB) and highlight color (ARGB).
  final int? color;
  final int? highlight;
  final String? font;

  bool get isBlank =>
      bold == null &&
      italic == null &&
      underline == null &&
      strike == null &&
      color == null &&
      highlight == null &&
      font == null;

  /// Same format (ignores range).
  bool sameStyle(TextRun o) =>
      bold == o.bold &&
      italic == o.italic &&
      underline == o.underline &&
      strike == o.strike &&
      color == o.color &&
      highlight == o.highlight &&
      font == o.font;

  TextRun withRange(int s, int e) => TextRun(s, e,
      bold: bold,
      italic: italic,
      underline: underline,
      strike: strike,
      color: color,
      highlight: highlight,
      font: font);

  /// [clearColor]/[clearHighlight]/[clearFont] They give back the field to "heior."
  TextRun copyStyle({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    int? color,
    int? highlight,
    String? font,
    bool clearColor = false,
    bool clearHighlight = false,
    bool clearFont = false,
  }) =>
      TextRun(start, end,
          bold: bold ?? this.bold,
          italic: italic ?? this.italic,
          underline: underline ?? this.underline,
          strike: strike ?? this.strike,
          color: clearColor ? null : (color ?? this.color),
          highlight: clearHighlight ? null : (highlight ?? this.highlight),
          font: clearFont ? null : (font ?? this.font));

  Map<String, dynamic> toJson() => {
        's': start,
        'e': end,
        if (bold != null) 'b': bold,
        if (italic != null) 'i': italic,
        if (underline != null) 'u': underline,
        if (strike != null) 'k': strike,
        if (color != null) 'c': color,
        if (highlight != null) 'h': highlight,
        if (font != null) 'f': font,
      };

  factory TextRun.fromJson(Map<String, dynamic> j) => TextRun(
        (j['s'] as num).toInt(),
        (j['e'] as num).toInt(),
        bold: j['b'] as bool?,
        italic: j['i'] as bool?,
        underline: j['u'] as bool?,
        strike: j['k'] as bool?,
        color: (j['c'] as num?)?.toInt(),
        highlight: (j['h'] as num?)?.toInt(),
        font: j['f'] as String?,
      );
}

/// Apply [change] to range format `[start, end)` and returns the related sections (sorted, with no
/// blank and equal sections).
List<TextRun> applyRunStyle(
  List<TextRun> runs,
  int start,
  int end,
  TextRun Function(TextRun) change,
) {
  if (end <= start) return runs;
  final cuts = <int>{start, end};
  for (final r in runs) {
    cuts..add(r.start)..add(r.end);
  }
  final points = cuts.toList()..sort();
  final out = <TextRun>[];
  for (var i = 0; i + 1 < points.length; i++) {
    final a = points[i], b = points[i + 1];
    var seg = TextRun(a, b);
    for (final r in runs) {
      if (r.start <= a && r.end >= b) {
        seg = r.withRange(a, b);
        break;
      }
    }
    if (a >= start && b <= end) seg = change(seg).withRange(a, b);
    if (seg.isBlank) continue;
    if (out.isNotEmpty && out.last.end == a && out.last.sameStyle(seg)) {
      out[out.length - 1] = out.last.withRange(out.last.start, b);
    } else {
      out.add(seg);
    }
  }
  return out;
}

/// The character form at [index] (or blank).
TextRun runAt(List<TextRun> runs, int index) {
  for (final r in runs) {
    if (r.start <= index && index < r.end) return r;
  }
  return TextRun(index, index + 1);
}

/// Returns sections after editing text from [oldText] a [newText]: the later sections are moved and
/// at the end of a section they are structured with its format (as with Word / Docs).
List<TextRun> adjustRunsForEdit(
    List<TextRun> runs, String oldText, String newText) {
  if (runs.isEmpty || oldText == newText) return runs;
  final minLen = oldText.length < newText.length ? oldText.length : newText.length;
  var p = 0;
  while (p < minLen && oldText.codeUnitAt(p) == newText.codeUnitAt(p)) {
    p++;
  }
  var s = 0;
  while (s < minLen - p &&
      oldText.codeUnitAt(oldText.length - 1 - s) ==
          newText.codeUnitAt(newText.length - 1 - s)) {
    s++;
  }
  final oldEnd = oldText.length - s;
  final ins = newText.length - p - s;
  final delta = ins - (oldEnd - p);
  final out = <TextRun>[];
  for (final r in runs) {
    int a, b;
    if (r.end <= p) {
      a = r.start;
      b = (r.end == p && ins > 0) ? r.end + ins : r.end;
    } else if (r.start >= oldEnd) {
      a = r.start + delta;
      b = r.end + delta;
    } else if (r.start < p && r.end > oldEnd) {
      a = r.start;
      b = r.end + delta;
    } else if (r.start < p) {
      a = r.start;
      b = p + ins;
    } else if (r.end > oldEnd) {
      a = p + ins;
      b = r.end + delta;
    } else {
      continue; // tramo dentro de lo borrado
    }
    if (b > a) out.add(r.withRange(a, b));
  }
  return out;
}

/// A text box with an overlap with the canvas.
///
/// Stores text content, place, size and style. The box format ([bold], [fontFamily])) is the
/// starting point. [runs] and write them with sections (highlight or color only a part).
class TextItem {
  final String id;

  /// The centre of the item at world coordinates.
  double x;
  double y;

  /// Wide text box in world units.
  double width;

  /// Content of text.
  String text;

  /// Flow size in world units.
  double fontSize;

  /// Text color (ARGB).
  int colorValue;

  /// Index of the layer to which it belongs.
  final int layerIndex;

  /// Go from the target page if this text is an internal link (backlink).
  final String? linkToPageId;

  // -- -- box format -- --
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;

  /// Alignment: `left`, `center` or `right`.
  final String align;

  /// One from [families].
  final String fontFamily;

  /// Interlining (letter-size multiplier).
  final double lineHeight;

  /// Section format (immutable: to change, create another list).
  final List<TextRun> runs;

  static const alignments = ['left', 'center', 'right'];

  /// families available. `sans`/`serif`/`mono` are those of the system and the rest are packed
  /// (`assets/fonts`, OFL license).
  static const families = [
    'sans',
    'lato',
    'serif',
    'lora',
    'playfair',
    'oswald',
    'mono',
    'sourcecode',
    'caveat',
    'indie',
    'pacifico',
  ];

  TextItem({
    required this.id,
    required this.x,
    required this.y,
    required this.width,
    required this.text,
    this.fontSize = 18,
    this.colorValue = 0xFF1A1A1A, // kDefaultStrokeColor.toARGB32()
    this.layerIndex = 0,
    this.linkToPageId,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.align = 'left',
    this.fontFamily = 'sans',
    this.lineHeight = 1.3,
    this.runs = const [],
  });

  Color get color => Color(colorValue);

  /// Reactual height of text already mattered (measured with the same style as canvas and editor,
  /// so matching what you see).
  double get height => measureTextItemHeight(this);

  Rect get rect => Rect.fromCenter(
        center: Offset(x, y),
        width: width,
        height: height,
      );

  bool contains(Offset worldPoint) => rect.inflate(6).contains(worldPoint);

  TextItem copyWith({
    String? id,
    double? x,
    double? y,
    double? width,
    String? text,
    double? fontSize,
    int? colorValue,
    int? layerIndex,
    String? linkToPageId,
    bool clearLink = false,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    String? align,
    String? fontFamily,
    double? lineHeight,
    List<TextRun>? runs,
  }) =>
      TextItem(
        id: id ?? this.id,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        text: text ?? this.text,
        fontSize: fontSize ?? this.fontSize,
        colorValue: colorValue ?? this.colorValue,
        layerIndex: layerIndex ?? this.layerIndex,
        linkToPageId: clearLink ? null : (linkToPageId ?? this.linkToPageId),
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        strike: strike ?? this.strike,
        align: align ?? this.align,
        fontFamily: fontFamily ?? this.fontFamily,
        lineHeight: lineHeight ?? this.lineHeight,
        runs: runs ?? this.runs,
      );

  factory TextItem.fromJson(Map<String, dynamic> json) => TextItem(
        id: json['id'] as String,
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        width: (json['w'] as num).toDouble(),
        text: json['text'] as String? ?? '',
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
        colorValue: (json['color'] as num?)?.toInt() ?? 0xFF1A1A1A, // kDefaultStrokeColor.toARGB32()
        layerIndex: (json['layer'] as num?)?.toInt() ?? 0,
        linkToPageId: json['linkToPage'] as String?,
        bold: json['b'] as bool? ?? false,
        italic: json['i'] as bool? ?? false,
        underline: json['u'] as bool? ?? false,
        strike: json['k'] as bool? ?? false,
        align: json['align'] as String? ?? 'left',
        fontFamily: json['font'] as String? ?? 'sans',
        lineHeight: (json['lh'] as num?)?.toDouble() ?? 1.3,
        runs: [
          for (final r in json['runs'] as List? ?? const [])
            TextRun.fromJson(r as Map<String, dynamic>),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'w': width,
        'text': text,
        'fontSize': fontSize,
        'color': colorValue,
        if (layerIndex != 0) 'layer': layerIndex,
        if (linkToPageId != null) 'linkToPage': linkToPageId,
        if (bold) 'b': true,
        if (italic) 'i': true,
        if (underline) 'u': true,
        if (strike) 'k': true,
        if (align != 'left') 'align': align,
        if (fontFamily != 'sans') 'font': fontFamily,
        if (lineHeight != 1.3) 'lh': lineHeight,
        if (runs.isNotEmpty) 'runs': [for (final r in runs) r.toJson()],
      };
}
