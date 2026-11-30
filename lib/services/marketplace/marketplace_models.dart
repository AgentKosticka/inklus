// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Color;

import '../../models/template.dart';

/// The market package (v1).
enum PackType {
  /// Page templates: parametric (raided, grid) or with an image.
  template,

  /// Color paddle for pens.
  palette,

  /// PNG stick to be inserted into the page.
  stickers,
}

/// A package's downloadable file with its fingerprint to check.
class PackFile {
  const PackFile({required this.path, required this.sha256, required this.size});

  /// relative path at the market repository (`packs/<id>/…`).
  final String path;
  final String sha256;
  final int size;

  factory PackFile.fromJson(Map<String, dynamic> j) => PackFile(
        path: j['path'] as String,
        sha256: (j['sha256'] as String).toLowerCase(),
        size: (j['size'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {'path': path, 'sha256': sha256, 'size': size};
}

/// A template inside a package: parametric ([params]) or with an image.
class PackTemplate {
  const PackTemplate({required this.name, this.params, this.image, this.infinite = false});

  final String name;
  final Map<String, dynamic>? params;
  final String? image;
  final bool infinite;

  factory PackTemplate.fromJson(Map<String, dynamic> j) => PackTemplate(
        name: j['name'] as String? ?? 'Plantilla',
        params: j['params'] as Map<String, dynamic>?,
        image: j['image'] as String?,
        infinite: j['infinite'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        if (params != null) 'params': params,
        if (image != null) 'image': image,
        if (infinite) 'infinite': true,
      };

  /// Page template from parameters (integrated types).
  PageTemplate? toPageTemplate() {
    final p = params;
    if (p == null) return null;
    final type = templateTypeFromName(p['type'] as String? ?? 'ruled');
    return PageTemplate(
      type: type,
      spacing: ((p['spacing'] as num?)?.toDouble() ?? 52).clamp(8, 400).toDouble(),
      lineColorValue: parseHexColor(p['lineColor'] as String?)?.toARGB32() ?? 0xFF9DB6D9,
      infiniteFill: p['infinite'] as bool? ?? true,
    );
  }
}

/// Package published in the catalogue.
class MarketplacePack {
  const MarketplacePack({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.author,
    required this.license,
    required this.version,
    this.tags = const [],
    this.preview,
    this.templates = const [],
    this.palette = const [],
    this.stickers = const [],
    this.files = const [],
  });

  final String id;
  final String name;
  final String description;
  final PackType type;
  final String author;

  /// The SPDX license of the contents (e.g. CC0-1.0, CC-BY-4.0).
  final String license;
  final String version;
  final List<String> tags;

  /// A preview (relative and optional).
  final String? preview;
  final List<PackTemplate> templates;
  final List<Color> palette;

  /// relative routes of stickers (they should also be [files]).
  final List<String> stickers;
  final List<PackFile> files;

  int get totalSize => files.fold(0, (n, f) => n + f.size);

  factory MarketplacePack.fromJson(Map<String, dynamic> j) => MarketplacePack(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String? ?? '',
        type: PackType.values.byName(j['type'] as String),
        author: j['author'] as String? ?? 'Anónimo',
        license: j['license'] as String? ?? 'CC0-1.0',
        version: j['version'] as String? ?? '1.0.0',
        tags: (j['tags'] as List? ?? []).map((e) => e as String).toList(),
        preview: j['preview'] as String?,
        templates: (j['templates'] as List? ?? [])
            .map((e) => PackTemplate.fromJson(e as Map<String, dynamic>))
            .toList(),
        palette: (j['palette'] as List? ?? [])
            .map((e) => parseHexColor(e as String))
            .whereType<Color>()
            .toList(),
        stickers: (j['stickers'] as List? ?? []).map((e) => e as String).toList(),
        files: (j['files'] as List? ?? [])
            .map((e) => PackFile.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'type': type.name,
        'author': author,
        'license': license,
        'version': version,
        if (tags.isNotEmpty) 'tags': tags,
        if (preview != null) 'preview': preview,
        if (templates.isNotEmpty) 'templates': [for (final t in templates) t.toJson()],
        if (palette.isNotEmpty)
          'palette': [for (final c in palette) toHexColor(c)],
        if (stickers.isNotEmpty) 'stickers': stickers,
        if (files.isNotEmpty) 'files': [for (final f in files) f.toJson()],
      };
}

/// Package installed: package + where your files remained.
class InstalledPack {
  const InstalledPack({
    required this.pack,
    required this.localFiles,
    this.libraryTemplateIds = const [],
  });

  final MarketplacePack pack;

  /// relative range of catalogue → local route.
  final Map<String, String> localFiles;

  /// Retirement with an image added to "My templates" (to remove them after Uninstall).
  final List<String> libraryTemplateIds;

  factory InstalledPack.fromJson(Map<String, dynamic> j) => InstalledPack(
        pack: MarketplacePack.fromJson(j['pack'] as Map<String, dynamic>),
        localFiles: (j['files'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, v as String)),
        libraryTemplateIds:
            (j['libraryTemplates'] as List? ?? []).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() => {
        'pack': pack.toJson(),
        'files': localFiles,
        'libraryTemplates': libraryTemplateIds,
      };
}

/// `#RRGGBB` / `#AARRGGBB` → Color (null if not valid).
Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  final h = hex.replaceFirst('#', '');
  if (!RegExp(r'^([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(h)) return null;
  final v = int.parse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return Color(v);
}

String toHexColor(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
