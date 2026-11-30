// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/models/document.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/file_utils.dart';
import 'package:inklus/services/storage_service.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('inklus_test_');
    storage = StorageService(baseDir: tempDir);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('StorageService', () {
    test('create keeps document and lists them in the index', () async {
      final doc = await storage.create(title: 'Matemáticas');

      final metas = await storage.loadIndex();
      expect(metas.length, 1);
      expect(metas.first.id, doc.id);
      expect(metas.first.title, 'Matemáticas');

      final loaded = await storage.load(doc.id);
      expect(loaded, isNotNull);
      expect(loaded!.id, doc.id);
      expect(loaded.title, 'Matemáticas');
      expect(loaded.pages.length, 1);
    });

    test('Load from an missing id returns null', () async {
      expect(await storage.load('doc_inexistente'), isNull);
    });

    test('save updates title and index', () async {
      final doc = await storage.create(title: 'Original');
      doc.title = 'Renombrado';
      await storage.save(doc);

      final metas = await storage.loadIndex();
      expect(metas.length, 1);
      expect(metas.first.title, 'Renombrado');
      expect((await storage.load(doc.id))!.title, 'Renombrado');
    });

    test('rename updates document and index', () async {
      final doc = await storage.create(title: 'Antes');
      await storage.rename(doc.id, 'Después');

      expect((await storage.load(doc.id))!.title, 'Después');
      final metas = await storage.loadIndex();
      expect(metas.first.title, 'Después');
    });

    test('double creates a profound copies with new id and title', () async {
      final doc = await storage.create(title: 'Apuntes');
      final page = doc.pages.first;
      page.strokes.add(
        Stroke(
          id: 'st_x',
          points: const [StrokePoint(0, 0, 0.5), StrokePoint(5, 5, 0.5)],
          tool: ToolType.pen,
          colorValue: 0xFF000000,
          size: 3,
        ),
      );
      await storage.save(doc);

      final copy = await storage.duplicate(doc.id);

      expect(copy.id, isNot(doc.id));
      expect(copy.title, 'Apuntes (copia)');
      expect(copy.pages.length, doc.pages.length);
      expect(copy.pages.first.strokes.length, 1);
      expect(copy.pages.first.strokes.first.id, 'st_x');

      final metas = await storage.loadIndex();
      expect(metas.length, 2);
    });

    test('delete removes file and index entry', () async {
      final doc = await storage.create(title: 'Temporal');
      await storage.delete(doc.id);

      expect(await storage.load(doc.id), isNull);
      expect((await storage.loadIndex()).length, 0);

      final docFile =
          File('${tempDir.path}/documents/${doc.id}.json');
      expect(docFile.existsSync(), isFalse);
    });

    test('The index is ordered by updatedAt descend', () async {
      final a = await storage.create(title: 'A');
      final b = await storage.create(title: 'B');

      // A was later touched (on the app does CanvasController. _ touch).
      await Future<void>.delayed(const Duration(milliseconds: 5));
      a.title = 'A (editado)';
      a.updatedAt = DateTime.now();
      await storage.save(a);

      final metas = await storage.loadIndex();
      expect(metas.length, 2);
      expect(metas.first.id, a.id);
      expect(metas.last.id, b.id);
    });

    test('The old current_document.json to new format', () async {
      final legacy = File('${tempDir.path}/current_document.json');
      final doc = Document.newBlank(title: 'Legacy');
      legacy.writeAsStringSync(jsonEncode(doc.toJson()));

      final metas = await storage.loadIndex();

      expect(metas.length, 1);
      expect(metas.first.title, 'Legacy');
      // Legacy goes after migration.
      expect(legacy.existsSync(), isFalse);
      // The content lives at notebooks / < id > .json + notes / note _ < id > .json
      final nbFile = File('${tempDir.path}/notebooks/${doc.id}.json');
      expect(nbFile.existsSync(), isTrue);
      final noteFile = File('${tempDir.path}/notes/note_${doc.id}.json');
      expect(noteFile.existsSync(), isTrue);
    });

    test('without previous data the index\'s empty and doesn\'t migrate anything', () async {
      final metas = await storage.loadIndex();
      expect(metas, isEmpty);
    });
  });

  group('Respaldo local completo', () {
    test('exportFullBackup + importFullBackup restore Notebook + Note and Images',
        () async {
      final imagesDir = Directory('${tempDir.path}/images')..createSync();
      final img = File('${imagesDir.path}/foto.png')..writeAsBytesSync([1, 2, 3]);

      final nb = await storage.createNotebook(title: 'Física');
      final note = nb.notes.first;
      note.pages.first.images.add(ImageItem(
        id: 'img_1',
        localPath: img.path,
        x: 0,
        y: 0,
        width: 10,
        height: 10,
      ));
      await storage.saveNote(nb.id, note);
      await storage.setFavorite(nb.id, true);

      final zip = await storage.exportFullBackup();

      // Reput with "other computer" (another base folder).
      final otherDir = Directory.systemTemp.createTempSync('inklus_restore_');
      try {
        final other = StorageService(baseDir: otherDir);
        final count = await other.importFullBackup(zip);
        expect(count, 1);

        final metas = await other.loadIndex();
        expect(metas.single.title, 'Física');
        expect(metas.single.favorite, isTrue);

        final restored = await other.loadNotebook(nb.id);
        expect(restored, isNotNull);
        final restoredImg = restored!.notes.first.pages.first.images.single;
        // The absolute path re- mapes to the new base folder.
        expect(restoredImg.localPath, '${otherDir.path}/images/foto.png');
        expect(File(restoredImg.localPath).readAsBytesSync(), [1, 2, 3]);
      } finally {
        otherDir.deleteSync(recursive: true);
      }
    });

    test('importFullBackup fusiona: conserva cuadernos locales', () async {
      final a = await storage.createNotebook(title: 'A');
      final zip = await storage.exportFullBackup();

      final otherDir = Directory.systemTemp.createTempSync('inklus_merge_');
      try {
        final other = StorageService(baseDir: otherDir);
        final local = await other.createNotebook(title: 'Local');
        await other.importFullBackup(zip);
        final ids = (await other.loadIndex()).map((m) => m.id).toSet();
        expect(ids, {a.id, local.id});
      } finally {
        otherDir.deleteSync(recursive: true);
      }
    });

    test('importFullBackup Ignore routes with.. (zip-slip)', () async {
      final archive = Archive()
        ..addFile(ArchiveFile('images/../../evil.txt', 1, [65]))
        ..addFile(ArchiveFile('/abs.txt', 1, [65]));
      final zip = Uint8List.fromList(ZipEncoder().encode(archive));

      await storage.importFullBackup(zip);
      expect(File('${tempDir.parent.path}/evil.txt').existsSync(), isFalse);
      expect(File('/abs.txt').existsSync(), isFalse);
    });

    test('old backup (only documents) migrates to Notebook + Note', () async {
      final doc = Document.newBlank(title: 'Viejo');
      final archive = Archive()
        ..addFile(ArchiveFile.string(
            'documents/${doc.id}.json', jsonEncode(doc.toJson())))
        ..addFile(ArchiveFile.string(
            'index.json',
            jsonEncode({
              'documents': [
                {'id': doc.id, 'title': 'Viejo', 'updatedAt': doc.updatedAt.toIso8601String()}
              ]
            })));
      final zip = Uint8List.fromList(ZipEncoder().encode(archive));

      final count = await storage.importFullBackup(zip);
      expect(count, 1);
      final metas = await storage.loadIndex();
      expect(metas.single.title, 'Viejo');
      expect(await storage.loadNotebook(doc.id), isNotNull);
    });
  });

  group('Rebustness of the Index', () {
    test('corrupt index is rebuilt from notebooks /', () async {
      final a = await storage.createNotebook(title: 'Uno');
      final b = await storage.createNotebook(title: 'Dos');
      File('${tempDir.path}/index.json').writeAsStringSync('{"formatVers');

      final metas = await storage.loadIndex();
      expect(metas.map((m) => m.id).toSet(), {a.id, b.id});
    });

    test('index entries written by 2.1.0 (with syncEnabled) still load', () {
      final meta = NotebookMeta.fromJson({
        'id': 'nb_1',
        'title': 'Old',
        'updatedAt': '2026-01-01T00:00:00.000',
        'syncEnabled': false,
        'fav': true,
      });
      expect(meta.title, 'Old');
      expect(meta.favorite, isTrue);
      expect(meta.toJson().containsKey('syncEnabled'), isFalse);
    });

    test('concurrently saved do not lose index inputs', () async {
      final nbs = await Future.wait(
        List.generate(8, (i) => storage.createNotebook(title: 'NB $i')),
      );
      final metas = await storage.loadIndex();
      expect(metas.length, nbs.length);
    });

    test('safeJoin rechaza rutas peligrosas', () {
      expect(safeJoin('/base', 'images/a.png'), '/base/images/a.png');
      expect(safeJoin('/base', '../x'), isNull);
      expect(safeJoin('/base', 'images/../../x'), isNull);
      expect(safeJoin('/base', '/etc/passwd'), isNull);
      expect(safeJoin('/base', 'C:/x'), isNull);
      expect(safeJoin('/base', 'images/'), isNull);
    });

    test('writeAtomic no deja temporales', () async {
      final f = File('${tempDir.path}/x.json');
      await writeAtomic(f, '{"a":1}');
      await writeAtomic(f, '{"a":2}');
      expect(f.readAsStringSync(), '{"a":2}');
      expect(tempDir.listSync().where((e) => e.path.contains('.tmp-')), isEmpty);
    });
  });

  group('Unrewrote notes', () {
    File noteFile(String id) => File('${tempDir.path}/notes/$id.json');

    test('saveNote keeps them on disc updatedAt That\'s his place.', () async {
      final nb = await storage.createNotebook(title: 'Fechas');
      final note = nb.notes.first;
      final before = note.updatedAt;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      await storage.saveNote(nb.id, note);

      final onDisk = (await storage.loadNote(note.id))!.updatedAt;
      expect(onDisk.isAfter(before), isTrue);
      expect(onDisk, note.updatedAt);
    });

    test('createNote, renameNote and duplicateNote Do not touch the other notes',
        () async {
      final nb = await storage.createNotebook(title: 'Grande');
      final first = nb.notes.first;
      final stamp = DateTime(2001);
      noteFile(first.id).setLastModifiedSync(stamp);

      final created = await storage.createNote(nb.id, title: 'Nueva');
      await storage.renameNote(nb.id, created.id, 'Renombrada');
      final copy = await storage.duplicateNote(nb.id, created.id);

      expect(noteFile(first.id).lastModifiedSync(), stamp);
      final loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.notes.map((n) => n.id), [first.id, created.id, copy.id]);
      expect(loaded.notes[1].title, 'Renombrada');
    });

    test('deleteNote Take the note but never the last note', () async {
      final nb = await storage.createNotebook(title: 'Borrar');
      final extra = await storage.createNote(nb.id);

      await storage.deleteNote(nb.id, extra.id);
      var loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.notes.map((n) => n.id), [nb.notes.first.id]);
      expect(noteFile(extra.id).existsSync(), isFalse);

      await storage.deleteNote(nb.id, nb.notes.first.id);
      loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.notes.length, 1);
    });

    test('rename, color and labels update notebook and index', () async {
      final nb = await storage.createNotebook(title: 'Antes', colorValue: 0xFF112233);
      await storage.renameNotebook(nb.id, 'Después');
      await storage.setNotebookTags(nb.id, ['física']);
      await storage.setNotebookColor(nb.id, null);

      final meta = (await storage.loadIndex()).single;
      expect(meta.title, 'Después');
      expect(meta.tags, ['física']);
      expect(meta.colorValue, isNull);
      final loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.title, 'Después');
      expect(loaded.tags, ['física']);
      expect(loaded.colorValue, isNull);
      expect(loaded.notes.length, 1);
    });

    test('createNote in an nonexistent notebook does not leave an orphan note',
        () async {
      await expectLater(storage.createNote('nb_no_existe'), throwsStateError);
      final notesDir = Directory('${tempDir.path}/notes');
      final left = notesDir.existsSync() ? notesDir.listSync() : const [];
      expect(left, isEmpty);
    });

    test('writeJsonAtomic at background writes the same JSON', () async {
      final f = File('${tempDir.path}/big.json');
      final json = {'a': List.generate(1000, (i) => {'x': i, 'y': i / 2})};
      await writeJsonAtomic(f, json, background: true);
      expect(jsonDecode(f.readAsStringSync()), json);
      expect(tempDir.listSync().where((e) => e.path.contains('.tmp-')), isEmpty);
    });
  });

  group('Papelera', () {
    Directory trash() => Directory('${tempDir.path}/trash');

    test('A deleted notebook is an entry with his notes and his date', () async {
      final nb = await storage.createNotebook(title: 'Física');
      await storage.createNote(nb.id, title: 'Tema 2');
      await storage.deleteNotebook(nb.id);

      final entries = await storage.loadTrash();
      expect(entries.single.id, nb.id);
      expect(entries.single.kind, TrashKind.notebook);
      expect(entries.single.noteCount, 2);
      expect(DateTime.now().difference(entries.single.deletedAt).inMinutes, 0);
    });

    test('A purified note goes back to his notebook', () async {
      final nb = await storage.createNotebook(title: 'Química');
      final extra = await storage.createNote(nb.id, title: 'Enlaces');
      await storage.deleteNote(nb.id, extra.id);

      final entry = (await storage.loadTrash()).single;
      expect(entry.kind, TrashKind.note);
      expect(entry.notebookTitle, 'Química');

      await storage.restoreFromTrash(extra.id);
      final loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.notes.map((n) => n.id), contains(extra.id));
      expect(await storage.loadTrash(), isEmpty);
      expect((await storage.loadIndex()).length, 1, reason: 'sin cuaderno nuevo');
    });

    test('If his notebook doesn\'t exist anymore, his note goes back to a new one.', () async {
      final nb = await storage.createNotebook(title: 'Historia');
      final extra = await storage.createNote(nb.id, title: 'Roma');
      await storage.deleteNote(nb.id, extra.id);
      await storage.deleteNotebook(nb.id);
      await storage.purgeFromTrash(nb.id);

      await storage.restoreFromTrash(extra.id);
      final metas = await storage.loadIndex();
      expect(metas.single.title, 'Historia');
      final restored = (await storage.loadNotebook(metas.single.id))!;
      expect(restored.notes.single.title, 'Roma');
    });

    test('definitely erase a notebook and his notes', () async {
      final nb = await storage.createNotebook(title: 'Temporal');
      await storage.deleteNotebook(nb.id);
      await storage.purgeFromTrash(nb.id);
      expect(trash().listSync(), isEmpty);
    });

    test('Reforms a notebook regains all his notes', () async {
      final nb = await storage.createNotebook(title: 'Arte');
      final n2 = await storage.createNote(nb.id, title: 'Color');
      await storage.deleteNotebook(nb.id);
      await storage.restoreFromTrash(nb.id);

      final loaded = (await storage.loadNotebook(nb.id))!;
      expect(loaded.notes.map((n) => n.id), [nb.notes.first.id, n2.id]);
      expect(await storage.loadTrash(), isEmpty);
      final raw = File('${tempDir.path}/notebooks/${nb.id}.json').readAsStringSync();
      expect(raw.contains('_trash'), isFalse);
    });

    test('That\'s what\'s been going on for more than 30 days and it\'s been been been been been been been been been been by itself.', () async {
      final nb = await storage.createNotebook(title: 'Viejo');
      await storage.deleteNotebook(nb.id);
      final f = File('${trash().path}/${nb.id}.json');
      final json = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      json['_trash'] = {
        'deletedAt':
            DateTime.now().subtract(const Duration(days: 31)).toIso8601String(),
      };
      f.writeAsStringSync(jsonEncode(json));

      expect(await storage.loadTrash(), isEmpty);
      expect(trash().listSync(), isEmpty, reason: 'también sus notas');
    });
  });
}
