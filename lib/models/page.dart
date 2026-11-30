// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';
import 'id.dart';
import 'construction.dart';
import 'image_item.dart';
import 'stroke.dart';
import 'template.dart';
import 'text_item.dart';

/// Metadata for a layer on a notebook page.
class Layer {
  String name;
  bool visible;
  bool locked;

  /// Layer opacity, from transparent (0.0) to opaque (1.0).
  double opacity;

  Layer({
    required this.name,
    this.visible = true,
    this.locked = false,
    this.opacity = 1.0,
  });

  Layer copyWith({
    String? name,
    bool? visible,
    bool? locked,
    double? opacity,
  }) =>
      Layer(
        name: name ?? this.name,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        opacity: opacity ?? this.opacity,
      );

  factory Layer.fromJson(Map<String, dynamic> json) => Layer(
        name: json['name'] as String? ?? 'Capa',
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'visible': visible,
        'locked': locked,
        if (opacity < 1.0) 'opacity': opacity,
      };
}

/// A page of the notebook: set of strokes and images about a template.
///
/// It holds layers: each figure and image can belong to a different layer. Section of the page
/// leading to another page of the same notebook (planners).
class PageLink {
  final Rect rect; // coordenadas de mundo
  final String toPageId;
  const PageLink(this.rect, this.toPageId);

  factory PageLink.fromJson(Map<String, dynamic> j) => PageLink(
        Rect.fromLTWH((j['x'] as num).toDouble(), (j['y'] as num).toDouble(),
            (j['w'] as num).toDouble(), (j['h'] as num).toDouble()),
        j['to'] as String,
      );

  Map<String, dynamic> toJson() =>
      {'x': rect.left, 'y': rect.top, 'w': rect.width, 'h': rect.height, 'to': toPageId};
}

/// The default layer is 0 (always exists). If JSON does not have layers, a "Layer 1" by default for
/// compatibility is created.
class Page {
  final String id;
  String name;
  final List<Stroke> strokes;
  final List<ImageItem> images;
  final List<TextItem> textItems;
  List<Construction> geometry;
  PageTemplate template;

  /// List of layers of this page. There's always at least one.
  List<Layer> layers;

  /// Page marked (appears outstanding and leaked in the pages).
  bool bookmarked;

  /// Links to other pages (a touch with his finger leapt to his page).
  final List<PageLink> links;

  Page({
    required this.id,
    required this.name,
    required this.strokes,
    required this.images,
    required this.template,
    List<Layer>? layers,
    List<TextItem>? textItems,
    List<Construction>? geometry,
    this.bookmarked = false,
    List<PageLink>? links,
  })  : geometry = geometry ?? [],
        layers = layers ?? [Layer(name: 'Capa 1')],
        textItems = textItems ?? [],
        links = links ?? [];

  /// True if [name] put it by the user (isn't Page 3), and PDF 2).
  bool get hasCustomName => !RegExp(r'^(Página|PDF) \d+( \(copia\))*$').hasMatch(name);

  factory Page.blank({String? id, String? name, PageTemplate? template}) =>
      Page(
        id: id ?? _newId(),
        name: name ?? 'Página 1',
        strokes: [],
        images: [],
        template: template ?? const PageTemplate(),
      );

  /// Fixed sheet with an image (PDF page, photo) background, of the standard width of the sheet and
  /// ratio of the image ([width]×[height] px).
  factory Page.background({
    required String name,
    required String path,
    required int width,
    required int height,
  }) {
    const w = PageTemplate.sheetWidth;
    return Page.blank(
      name: name,
      template: PageTemplate(
        type: TemplateType.custom,
        imagePath: path,
        infiniteFill: false,
        customWidth: w,
        customHeight: width == 0 ? PageTemplate.sheetHeight : w * height / width,
      ),
    );
  }

  static String _newId() => newId('pg');

  Page copyWith({
    String? id,
    String? name,
    List<Stroke>? strokes,
    List<ImageItem>? images,
    PageTemplate? template,
    List<Layer>? layers,
    List<TextItem>? textItems,
  }) =>
      Page(
        id: id ?? this.id,
        name: name ?? this.name,
        strokes: strokes ?? this.strokes,
        images: images ?? this.images,
        template: template ?? this.template,
        layers: layers ?? this.layers,
        textItems: textItems ?? this.textItems,
        geometry: List.of(geometry),
        bookmarked: bookmarked,
        links: List.of(links),
      );

  factory Page.fromJson(Map<String, dynamic> json) => Page(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Página',
        strokes: (json['strokes'] as List? ?? [])
            .map((s) => Stroke.fromJson(s as Map<String, dynamic>))
            .toList(),
        images: (json['images'] as List? ?? [])
            .map((i) => ImageItem.fromJson(i as Map<String, dynamic>))
            .toList(),
        template: PageTemplate.fromJson(
            json['template'] as Map<String, dynamic>? ?? const {}),
        layers: (json['layers'] as List?)
            ?.map((l) => Layer.fromJson(l as Map<String, dynamic>))
            .toList(),
        textItems: (json['textItems'] as List? ?? [])
            .map((t) => TextItem.fromJson(t as Map<String, dynamic>))
            .toList(),
        geometry: [for (final g in json['geometry'] as List? ?? []) Construction.fromJson(g as Map<String, dynamic>)],
        bookmarked: json['bookmarked'] as bool? ?? false,
        links: [
          for (final l in json['links'] as List? ?? const [])
            if (l is Map<String, dynamic>) PageLink.fromJson(l),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (geometry.isNotEmpty) 'geometry': geometry.map((g) => g.toJson()).toList(),
        'strokes': strokes.map((s) => s.toJson()).toList(),
        'images': images.map((i) => i.toJson()).toList(),
        'template': template.toJson(),
        'layers': layers.map((l) => l.toJson()).toList(),
        'textItems': textItems.map((t) => t.toJson()).toList(),
        if (bookmarked) 'bookmarked': true,
        if (links.isNotEmpty) 'links': [for (final l in links) l.toJson()],
      };
}
