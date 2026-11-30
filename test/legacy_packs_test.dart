// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/services/legacy_packs.dart';
import 'package:inklus/services/storage_service.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('inklus_legacy_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  LegacyPacks packs() => LegacyPacks(storage: StorageService(baseDir: tmp));

  test('nothing installed: empty lists', () async {
    expect(await packs().palettes(), isEmpty);
    expect(await packs().stickers(), isEmpty);
  });

  test('reads palettes and stickers written by 2.1.0 and skips broken files', () async {
    final dir = Directory('${tmp.path}/marketplace/installed')..createSync(recursive: true);
    final sticker = File('${tmp.path}/marketplace/packs/stk/star.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    File('${dir.path}/paleta-estudio.json').writeAsStringSync(jsonEncode({
      'pack': {
        'id': 'paleta-estudio',
        'name': 'Paleta Estudio',
        'type': 'palette',
        'palette': ['#1E3A8A', 'not a colour', '#DC2626'],
      },
      'files': <String, String>{},
      'libraryTemplates': <String>[],
    }));
    File('${dir.path}/stk.json').writeAsStringSync(jsonEncode({
      'pack': {
        'id': 'stk',
        'name': 'Stickers',
        'type': 'stickers',
        'stickers': ['packs/stk/star.png', 'packs/stk/gone.png'],
      },
      'files': {
        'packs/stk/star.png': sticker.path,
        'packs/stk/gone.png': '${tmp.path}/missing.png',
      },
    }));
    File('${dir.path}/broken.json').writeAsStringSync('{"pack": ');
    File('${dir.path}/odd.json').writeAsStringSync('[1, 2]');

    final palettes = await packs().palettes();
    expect(palettes.single.name, 'Paleta Estudio');
    expect(palettes.single.colors, const [Color(0xFF1E3A8A), Color(0xFFDC2626)]);
    expect(await packs().stickers(), [sticker.path]);
  });
}
