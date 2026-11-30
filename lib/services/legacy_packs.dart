// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'storage_service.dart';

/// Read-only access to the colour palettes and stickers that Inklus 2.1.0 and earlier stored under
/// `<base>/marketplace/installed/*.json`. Nothing is downloaded or written: the files are only
/// read so that content a user already has keeps showing up. Anything unreadable is skipped.
class LegacyPacks {
  LegacyPacks({StorageService? storage}) : _storage = storage ?? StorageService.instance;

  static final LegacyPacks instance = LegacyPacks();

  final StorageService _storage;
  Future<List<Map<String, dynamic>>>? _manifests;

  Future<List<Map<String, dynamic>>> _load() async {
    final result = <Map<String, dynamic>>[];
    try {
      final base = await _storage.baseDirectory();
      final dir = Directory('${base.path}/marketplace/installed');
      if (!await dir.exists()) return result;
      await for (final f in dir.list()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        try {
          final json = jsonDecode(await f.readAsString());
          if (json is Map<String, dynamic>) result.add(json);
        } catch (e) {
          debugPrint('LegacyPacks: skipping ${f.path}: $e');
        }
      }
    } catch (e) {
      debugPrint('LegacyPacks: $e');
    }
    return result;
  }

  /// Named palettes, in no particular order.
  Future<List<({String name, List<Color> colors})>> palettes() async {
    final out = <({String name, List<Color> colors})>[];
    for (final m in await (_manifests ??= _load())) {
      final pack = m['pack'];
      if (pack is! Map) continue;
      final hexes = pack['palette'];
      if (hexes is! List) continue;
      final colors = hexes.map(_parseHex).whereType<Color>().toList();
      final name = pack['name'];
      if (colors.isNotEmpty) out.add((name: name is String ? name : '', colors: colors));
    }
    return out;
  }

  /// Local paths of the sticker images that still exist on disk.
  Future<List<String>> stickers() async {
    final out = <String>[];
    for (final m in await (_manifests ??= _load())) {
      final pack = m['pack'];
      final files = m['files'];
      if (pack is! Map || files is! Map) continue;
      final refs = pack['stickers'];
      if (refs is! List) continue;
      for (final ref in refs) {
        final path = files[ref];
        if (path is String && File(path).existsSync()) out.add(path);
      }
    }
    return out;
  }

  /// `#RRGGBB` / `#AARRGGBB` → Color (null if not valid).
  static Color? _parseHex(Object? hex) {
    if (hex is! String) return null;
    final h = hex.replaceFirst('#', '');
    if (!RegExp(r'^([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(h)) return null;
    return Color(int.parse(h.length == 6 ? 'FF$h' : h, radix: 16));
  }
}
