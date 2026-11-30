// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/services/import_service.dart';
import 'package:inklus/services/inklus_format.dart';
import 'package:inklus/services/storage_service.dart';

/// Hostile / corrupt inputs: never write out of folder or launch `Error`Uncontrolled (RangeError,
/// TypeError), only exceptions.
void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('inklus_host_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Uint8List zip(Map<String, List<int>> files) {
    final a = Archive();
    files.forEach((n, b) => a.addFile(ArchiveFile(n, b.length, b)));
    return Uint8List.fromList(ZipEncoder().encode(a));
  }

  Future<Object?> outcome(Future<Object?> Function() f) async {
    try {
      await f();
      return null;
    } catch (e) {
      return e;
    }
  }

  test('Keep archive image paths inside the extraction directory',
      () async {
    final extract = Directory('${tmp.path}/a/b')..createSync(recursive: true);
    final nb = utf8.encode(jsonEncode({'id': 'nb', 'title': 't', 'noteIds': []}));
    final bytes = zip({
      'notebook.json': nb,
      'images/../../../evil.png': [1, 2, 3],
      'images/..\\..\\evil2.png': [1, 2, 3],
      'images//abs/evil3.png': [1, 2, 3],
    });
    await InklusFormat.importAuto(bytes, extractTo: extract);
    final escaped = tmp
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => !f.path.startsWith(extract.path))
        .toList();
    expect(escaped, isEmpty, reason: 'archivos fuera: $escaped');
  });

  test('Reject random and truncated ZIP archives with an exception', () async {
    final r = Random(5);
    final valid = zip({
      'notebook.json':
          utf8.encode(jsonEncode({'id': 'nb', 'title': 't', 'noteIds': []})),
    });
    final inputs = <Uint8List>[
      Uint8List(0),
      for (var i = 0; i < 40; i++)
        Uint8List.fromList(List.generate(r.nextInt(500), (_) => r.nextInt(256))),
      for (var i = 1; i < valid.length; i += 7) valid.sublist(0, i),
      for (var i = 0; i < 40; i++)
        (Uint8List.fromList(valid)..[r.nextInt(valid.length)] = r.nextInt(256)),
    ];
    final bad = <String>[];
    for (final b in inputs) {
      final e = await outcome(() => ImportService.importBytes(b,
          storage: StorageService(baseDir: tmp), extractTo: Directory('${tmp.path}/x')));
      if (e is Error) bad.add('${e.runtimeType} (${b.length} B)');
      final k = await outcome(() => ImportService.detect(b));
      if (k is Error) bad.add('detect ${k.runtimeType} (${b.length} B)');
    }
    expect(bad, isEmpty, reason: bad.take(5).join('; '));
  });

  test('Handle JSON fields of the wrong type without throwing an Error', () async {
    final cases = <Map<String, Object?>>[
      {'title': 't', 'noteIds': []}, // sin id
      {'id': 5, 'title': 't', 'noteIds': []},
      {'id': 'x', 'title': 't', 'noteIds': [1, 2]},
      {'id': 'x', 'title': 't', 'noteIds': 'no'},
      {'id': 'x', 'title': 3, 'noteIds': []},
      {'id': 'x', 'tags': [1, 2], 'noteIds': []},
    ];
    final bad = <String>[];
    for (final c in cases) {
      final e = await outcome(() => ImportService.importBytes(
          zip({'notebook.json': utf8.encode(jsonEncode(c))}),
          storage: StorageService(baseDir: tmp), extractTo: Directory('${tmp.path}/y')));
      if (e is Error) bad.add('$c → ${e.runtimeType}');
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
