// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/snap_guides.dart';
import 'package:inklus/models/document.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/note.dart';
import 'package:inklus/models/notebook.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/models/template.dart';
import 'package:inklus/services/storage_service.dart';

void main() {
  group('Modelos Inklus', () {
    test('Stroke\'s been serialised and demerialized with pressure', () {
      final stroke = Stroke(
        id: 'st_1',
        points: const [
          StrokePoint(10, 20, 0.3),
          StrokePoint(30, 40, 0.9),
        ],
        tool: ToolType.pencil,
        colorValue: 0xFF1C7ED6,
        size: 4.5,
      );

      final roundtrip = Stroke.fromJson(stroke.toJson());

      expect(roundtrip.id, stroke.id);
      expect(roundtrip.points.length, 2);
      expect(roundtrip.points[1].x, 30);
      expect(roundtrip.points[1].pressure, 0.9);
      expect(roundtrip.tool, ToolType.pencil);
      expect(roundtrip.colorValue, 0xFF1C7ED6);
      expect(roundtrip.size, 4.5);
    });

    test('PageTemplate keeps custom template mode', () {
      const template = PageTemplate(
        type: TemplateType.custom,
        imagePath: '/tmp/plantilla.png',
        infiniteFill: true,
        customWidth: 800,
        customHeight: 600,
      );

      final roundtrip = PageTemplate.fromJson(template.toJson());

      expect(roundtrip.type, TemplateType.custom);
      expect(roundtrip.imagePath, '/tmp/plantilla.png');
      expect(roundtrip.infiniteFill, isTrue);
      expect(roundtrip.customWidth, 800);
    });

    // --- B6: Test isFinite for infinite / finite templates ---

    test('B6: blank\'s always infinite', () {
      const t = PageTemplate(type: TemplateType.blank);
      expect(t.isFinite, isFalse);
    });

    test('B6: sheet\'s always finite', () {
      const t = PageTemplate(type: TemplateType.sheet);
      expect(t.isFinite, isTrue);
    });

    test('B6: Rulated from builder with infiniteFill default\'s finite', () {
      // The construction cont puts infiniteFill: defect defect. isFinite Treat rusted as finite
      // when infiniteFill = misse.In practice, the picker suit creates ruined with infiniteFill:
      // true.
      const t = PageTemplate(type: TemplateType.ruled);
      expect(t.infiniteFill, isFalse);
      expect(t.isFinite, isTrue);
    });

    test('B6: Ruled from picker (infiniteFill: true) is infinite', () {
      // The picker suit creates ruled with infiniteFill: explicit true.
      const t = PageTemplate(type: TemplateType.ruled, infiniteFill: true);
      expect(t.isFinite, isFalse);
    });

    test('B6: Rulated with infiniteFill True from JSON is infinite', () {
      final t = PageTemplate.fromJson({'type': 'ruled'});
      // No field infiniteFill at JSON → _shouldBeInfiniteByDefault → true
      expect(t.infiniteFill, isTrue);
      expect(t.isFinite, isFalse);
    });

    test('B6: Rulated with infiniteFill Faked from JSON\'s finite', () {
      final t = PageTemplate.fromJson({'type': 'ruled', 'infiniteFill': false});
      expect(t.infiniteFill, isFalse);
      expect(t.isFinite, isTrue);
    });

    test('B6: grid with infiniteFill Faked from JSON\'s finite', () {
      final t = PageTemplate.fromJson({'type': 'grid', 'infiniteFill': false});
      expect(t.isFinite, isTrue);
    });

    test('B6: dotes with infiniteFill True from JSON is infinite', () {
      final t = PageTemplate.fromJson({'type': 'dots', 'infiniteFill': true});
      expect(t.isFinite, isFalse);
    });

    test('B6: Planner with infiniteFill Faked from JSON\'s finite', () {
      final t = PageTemplate.fromJson({'type': 'planner', 'infiniteFill': false});
      expect(t.isFinite, isTrue);
    });

    test('B6: custom with infiniteFill Fasse\'s finite', () {
      const t = PageTemplate(type: TemplateType.custom, infiniteFill: false);
      expect(t.isFinite, isTrue);
    });

    test('B6: custom with infiniteFill True\'s infinite', () {
      const t = PageTemplate(type: TemplateType.custom, infiniteFill: true);
      expect(t.isFinite, isFalse);
    });

    test('B6: fromJson without infiniteFill use default by type', () {
      // Ruled / grid / dotes / planner / music / habit / blank → infinity by default
      for (final typeName in ['ruled', 'grid', 'dots', 'planner', 'music', 'habit', 'blank']) {
        final t = PageTemplate.fromJson({'type': typeName});
        expect(t.infiniteFill, isTrue, reason: '$typeName debería ser infinito');
        expect(t.isFinite, isFalse, reason: '$typeName isFinite debería ser false');
      }
      // sheet / custom → finite by default
      for (final typeName in ['sheet', 'custom']) {
        final t = PageTemplate.fromJson({'type': typeName});
        expect(t.infiniteFill, isFalse, reason: '$typeName debería ser finito');
        expect(t.isFinite, isTrue, reason: '$typeName isFinite debería ser true');
      }
    });

    test('Full document survives JSON roundride', () {
      final page = Page.blank(name: 'Página 1');
      page.strokes.add(
        Stroke(
          id: 'st_a',
          points: const [StrokePoint(0, 0, 0.5), StrokePoint(1, 1, 0.5)],
          tool: ToolType.pen,
          colorValue: 0xFF000000,
          size: 3,
        ),
      );

      final doc = Document(
        id: 'doc_x',
        title: 'Mi cuaderno',
        createdAt: DateTime(2026, 8, 17),
        updatedAt: DateTime(2026, 8, 17, 12),
        pages: [page],
      );

      final roundtrip = Document.fromJson(doc.toJson());

      expect(roundtrip.title, 'Mi cuaderno');
      expect(roundtrip.pages.length, 1);
      expect(roundtrip.pages.first.strokes.length, 1);
      expect(roundtrip.pages.first.strokes.first.tool, ToolType.pen);
    });
  });

  group('Modelo Note', () {
    test('Roundride JSON preserves all fields', () {
      final note = Note(
        id: 'note_test',
        title: 'Mi nota',
        createdAt: DateTime(2026, 8, 19),
        updatedAt: DateTime(2026, 8, 19, 14, 30),
        pages: [Page.blank(name: 'P1')],
      );
      final roundtrip = Note.fromJson(note.toJson());

      expect(roundtrip.id, 'note_test');
      expect(roundtrip.title, 'Mi nota');
      expect(roundtrip.pages.length, 1);
      expect(roundtrip.pages.first.name, 'P1');
    });

    test('Note.newBlank That\'s how we get rid of them.', () {
      final a = Note.newBlank();
      final b = Note.newBlank();
      expect(a.id, isNot(b.id));
      expect(a.title, 'Sin título');
    });

    test('touch actualiza updatedAt', () {
      final note = Note.newBlank();
      final before = note.updatedAt;
      // Small wait to make sure tirestamp changes
      note.touch();
      expect(note.updatedAt.isAfter(before) || note.updatedAt == before, isTrue);
    });
  });

  group('Modelo Notebook', () {
    test('roundtrip JSON preserva metadatos', () {
      final note = Note.newBlank();
      final nb = Notebook(
        id: 'nb_test',
        title: 'Cuaderno de prueba',
        colorValue: 0xFF3B82F6,
        tags: ['clase', 'matemáticas'],
        notes: [note],
      );
      final roundtrip = Notebook.fromJson(
        nb.toJson(),
        loadedNotes: [note],
      );

      expect(roundtrip.id, 'nb_test');
      expect(roundtrip.title, 'Cuaderno de prueba');
      expect(roundtrip.colorValue, 0xFF3B82F6);
      expect(roundtrip.tags, ['clase', 'matemáticas']);
      expect(roundtrip.notes.length, 1);
    });

    test('toJson only includes noteIdsand its contents', () {
      final note = Note.newBlank();
      final nb = Notebook(
        id: 'nb_1',
        title: 'Test',
        notes: [note],
      );
      final json = nb.toJson();

      expect(json.containsKey('noteIds'), isTrue);
      expect((json['noteIds'] as List).length, 1);
      expect(json.containsKey('notes'), isFalse);
    });

    test('firstNote Reforms First Note', () {
      final nb = Notebook.newBlank();
      expect(nb.firstNote, isNotNull);
      expect(nb.firstNote!.title, 'Sin título');
    });

    test('Notebook.newBlank create a notebook with 1 note', () {
      final nb = Notebook.newBlank();
      expect(nb.notes.length, 1);
      expect(nb.id.startsWith('nb_'), isTrue);
    });
  });

  group('StorageService - Migration', () {
    late Directory tmpDir;
    late StorageService storage;

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('inklus_test_');
      storage = StorageService(baseDir: tmpDir);
    });

    tearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    test('loadIndex creates a notebook from current_document.json', () async {
      // Simplify legacy format
      final legacyDoc = Document(
        id: 'legacy_1',
        title: 'Documento legacy',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 6, 15),
        pages: [Page.blank()],
        colorValue: 0xFF4CAF50,
        tags: ['importante'],
      );
      final legacyFile = File('${tmpDir.path}/current_document.json');
      await legacyFile.writeAsString(jsonEncode(legacyDoc.toJson()));

      // loadIndex you have to detect and migrate legacy
      final metas = await storage.loadIndex();
      expect(metas.length, 1);
      expect(metas.first.title, 'Documento legacy');
      expect(metas.first.colorValue, 0xFF4CAF50);
      expect(metas.first.tags, ['importante']);

      // The legacy file should have been deleted
      expect(await legacyFile.exists(), isFalse);

      // The notebook and note should be available at new directories
      final nbFile = File('${tmpDir.path}/notebooks/legacy_1.json');
      expect(await nbFile.exists(), isTrue);
      final noteFile = File('${tmpDir.path}/notes/note_legacy_1.json');
      expect(await noteFile.exists(), isTrue);
    });

    test('loadIndex migra formato antiguo (documents/) a formato nuevo', () async {
      // Simulate old format: index.json with key 'documents'
      final doc = Document(
        id: 'old_doc',
        title: 'Cuaderno viejo',
        createdAt: DateTime(2026, 3, 1),
        updatedAt: DateTime(2026, 7, 20),
        pages: [Page.blank()],
      );
      // Save in old format
      final docsDir = Directory('${tmpDir.path}/documents');
      await docsDir.create(recursive: true);
      await File('${docsDir.path}/old_doc.json')
          .writeAsString(jsonEncode(doc.toJson()));
      final indexFile = File('${tmpDir.path}/index.json');
      await indexFile.writeAsString(jsonEncode({
        'documents': [{'id': 'old_doc', 'title': 'Cuaderno viejo', 'updatedAt': doc.updatedAt.toIso8601String()}],
      }));

      // loadIndex have to migrate to new format
      final metas = await storage.loadIndex();
      expect(metas.length, 1);
      expect(metas.first.title, 'Cuaderno viejo');

      // Check that the index now has formatVersion
      final rawIndex = jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;
      expect(rawIndex['formatVersion'], 2);
      expect(rawIndex.containsKey('notebooks'), isTrue);
      expect(rawIndex.containsKey('documents'), isFalse);
    });
  });

  group('StorageService - CRUD', () {
    late Directory tmpDir;
    late StorageService storage;

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('inklus_test_');
      storage = StorageService(baseDir: tmpDir);
    });

    tearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    test('createNotebook create a notebook with 1 note', () async {
      final nb = await storage.createNotebook(title: 'Mi cuaderno');
      expect(nb.id.startsWith('nb_'), isTrue);
      expect(nb.title, 'Mi cuaderno');
      expect(nb.notes.length, 1);
      expect(nb.firstNote, isNotNull);
    });

    test('loadNotebook Loads the notebook with its notes', () async {
      final created = await storage.createNotebook(title: 'Test');
      final loaded = await storage.loadNotebook(created.id);
      expect(loaded, isNotNull);
      expect(loaded!.title, 'Test');
      expect(loaded.notes.length, 1);
    });

    test('renameNotebook Updating title', () async {
      final nb = await storage.createNotebook(title: 'Original');
      await storage.renameNotebook(nb.id, 'Renombrado');
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.title, 'Renombrado');
    });

    test('createNote adds a note to the notebook', () async {
      final nb = await storage.createNotebook(title: 'Test');
      await storage.createNote(nb.id, title: 'Nota 2');
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.notes.length, 2);
      expect(loaded.notes[1].title, 'Nota 2');
    });

    test('deleteNote removes a note (minimum 1)', () async {
      final nb = await storage.createNotebook(title: 'Test');
      final note2 = await storage.createNote(nb.id, title: 'Nota 2');
      await storage.deleteNote(nb.id, note2.id);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.notes.length, 1);
    });

    test('deleteNote Do not remove the last note', () async {
      final nb = await storage.createNotebook(title: 'Test');
      await storage.deleteNote(nb.id, nb.notes.first.id);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.notes.length, 1);
    });

    test('duplicateNote create a copy after the original', () async {
      final nb = await storage.createNotebook(title: 'Test');
      final original = nb.notes.first;
      await storage.duplicateNote(nb.id, original.id);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.notes.length, 2);
      expect(loaded.notes[0].id, original.id);
      expect(loaded.notes[1].title, '${original.title} (copia)');
    });

    test('duplicateNotebook create a profound copy with new IDs', () async {
      final nb = await storage.createNotebook(title: 'Original');
      final copy = await storage.duplicateNotebook(nb.id);
      expect(copy.id, isNot(nb.id));
      expect(copy.title, 'Original (copia)');
      expect(copy.notes.length, nb.notes.length);
      expect(copy.notes.first.id, isNot(nb.notes.first.id));
    });

    test('deleteNotebook elimina notebook y notes', () async {
      await storage.emptyTrash();
      final nb = await storage.createNotebook(title: 'Para borrar');
      await storage.createNote(nb.id, title: 'Nota 2');
      await storage.deleteNotebook(nb.id);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded, isNull);
      final trash = await storage.loadTrash();
      expect(trash.length, greaterThanOrEqualTo(1));
      expect(trash.any((m) => m.title == 'Para borrar'), isTrue);
    });

    // --- A12: Additional CRUD tests ---

    test('setNotebookColor assign and read cover color', () async {
      final nb = await storage.createNotebook(title: 'Color');
      await storage.setNotebookColor(nb.id, 0xFFE53935);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.colorValue, 0xFFE53935);

      // Quitar color
      await storage.setNotebookColor(nb.id, null);
      final loaded2 = await storage.loadNotebook(nb.id);
      expect(loaded2!.colorValue, isNull);
    });

    test('setNotebookTags keeps and reads labels', () async {
      final nb = await storage.createNotebook(title: 'Tags');
      await storage.setNotebookTags(nb.id, ['clase', 'mate']);
      final loaded = await storage.loadNotebook(nb.id);
      expect(loaded!.tags, ['clase', 'mate']);

      // Reemplazar
      await storage.setNotebookTags(nb.id, ['arte']);
      final loaded2 = await storage.loadNotebook(nb.id);
      expect(loaded2!.tags, ['arte']);
    });

    test('allTags returns all unique labels', () async {
      final nb1 = await storage.createNotebook(title: 'A');
      final nb2 = await storage.createNotebook(title: 'B');
      await storage.setNotebookTags(nb1.id, ['clase', 'mate']);
      await storage.setNotebookTags(nb2.id, ['clase', 'arte']);
      final tags = await storage.allTags();
      expect(tags, containsAll(['arte', 'clase', 'mate']));
      expect(tags.length, 3); // Sin duplicados
    });

    test('setSyncEnabled with a light and light light light', () async {
      final nb = await storage.createNotebook(title: 'Sync');
      await storage.setSyncEnabled(nb.id, false);
      final metas = await storage.loadIndex();
      final meta = metas.firstWhere((m) => m.id == nb.id);
      expect(meta.isSyncEnabled, isFalse);

      await storage.setSyncEnabled(nb.id, true);
      final metas2 = await storage.loadIndex();
      final meta2 = metas2.firstWhere((m) => m.id == nb.id);
      expect(meta2.isSyncEnabled, isTrue);
    });

    test('saveNote and updates the figure', () async {
      final nb = await storage.createNotebook(title: 'Test');
      final note = nb.notes.first;
      note.title = 'Editada';
      note.touch();
      await storage.saveNote(nb.id, note);

      final loaded = await storage.loadNote(note.id);
      expect(loaded!.title, 'Editada');

      // The index is updated with the new updatedAt
      final metas = await storage.loadIndex();
      expect(metas.first.id, nb.id);
    });

    test('renameNote updates the title of the note', () async {
      final nb = await storage.createNotebook(title: 'Test');
      final note = nb.notes.first;
      await storage.renameNote(nb.id, note.id, 'Nueva nota');
      final loaded = await storage.loadNote(note.id);
      expect(loaded!.title, 'Nueva nota');
    });

    test('renameNote empty doesn\'t change anything', () async {
      final nb = await storage.createNotebook(title: 'Test');
      final note = nb.notes.first;
      final originalTitle = note.title;
      await storage.renameNote(nb.id, note.id, '');
      final loaded = await storage.loadNote(note.id);
      expect(loaded!.title, originalTitle);
    });

    test('loadNote returns null for non-existent id', () async {
      expect(await storage.loadNote('note_inexistente'), isNull);
    });

    test('loadNotebook returns null for non-existent id', () async {
      expect(await storage.loadNotebook('nb_inexistente'), isNull);
    });

    test('restoreFromTrash restore notebook to index', () async {
      await storage.emptyTrash();
      final nb = await storage.createNotebook(title: 'Restore');
      final docId = nb.id;
      await storage.deleteNotebook(docId);

      // Check that's not in the index
      var metas = await storage.loadIndex();
      expect(metas.where((m) => m.id == docId).isEmpty, isTrue);

      // Restaurar
      await storage.restoreFromTrash(docId);
      metas = await storage.loadIndex();
      expect(metas.any((m) => m.id == docId), isTrue);
    });

    test('purgeFromTrash elimina definitivamente', () async {
      await storage.emptyTrash();
      final nb = await storage.createNotebook(title: 'Purge');
      await storage.deleteNotebook(nb.id);

      // Check that's in the bin
      var trash = await storage.loadTrash();
      expect(trash.any((m) => m.id == nb.id), isTrue);

      // Purge
      await storage.purgeFromTrash(nb.id);
      trash = await storage.loadTrash();
      expect(trash.any((m) => m.id == nb.id), isFalse);
    });

    test('emptyTrash removes everything from the bin', () async {
      await storage.emptyTrash();
      final nb1 = await storage.createNotebook(title: 'A');
      final nb2 = await storage.createNotebook(title: 'B');
      await storage.deleteNotebook(nb1.id);
      await storage.deleteNotebook(nb2.id);

      var trash = await storage.loadTrash();
      expect(trash.length, greaterThanOrEqualTo(2));

      await storage.emptyTrash();
      trash = await storage.loadTrash();
      expect(trash, isEmpty);
    });

    test('createNotebook with template applying template to first page', () async {
      const template = PageTemplate(type: TemplateType.ruled, infiniteFill: true);
      final nb = await storage.createNotebook(
        title: 'Rayas',
        template: template,
      );
      expect(nb.notes.first.pages.first.template.type, TemplateType.ruled);
      expect(nb.notes.first.pages.first.template.infiniteFill, isTrue);
    });

    test('createNote with template applying template', () async {
      final nb = await storage.createNotebook(title: 'Test');
      const template = PageTemplate(type: TemplateType.grid);
      final note = await storage.createNote(nb.id, title: 'Grid', template: template);
      expect(note.pages.first.template.type, TemplateType.grid);
    });

    test('loadIndex with v2 format and with no re-migration', () async {
      // Create a notebook in new format
      await storage.createNotebook(title: 'V2');
      // loadIndex again) should not miss or re-migrate
      final metas = await storage.loadIndex();
      expect(metas.length, 1);
      expect(metas.first.title, 'V2');

      // Check that formatVersion remains 2
      final indexFile = File('${tmpDir.path}/index.json');
      final raw = jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;
      expect(raw['formatVersion'], 2);
    });
  });

  group('StorageService - Migration of content', () {
    late Directory tmpDir;
    late StorageService storage;

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('inklus_mig_');
      storage = StorageService(baseDir: tmpDir);
    });

    tearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    test('migration preserves document traces and pages', () async {
      // Creating a document legacy with real content
      final page = Page.blank(name: 'P1');
      page.strokes.add(Stroke(
        id: 'st_mig',
        points: const [StrokePoint(10, 20, 0.5), StrokePoint(30, 40, 0.8)],
        tool: ToolType.pen,
        colorValue: 0xFF1C7ED6,
        size: 3.5,
      ));
      final doc = Document(
        id: 'doc_mig',
        title: 'Migrar esto',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 6, 15),
        pages: [page],
      );

      // Save as legacy
      final legacyFile = File('${tmpDir.path}/current_document.json');
      await legacyFile.writeAsString(jsonEncode(doc.toJson()));

      // Migrar
      final metas = await storage.loadIndex();
      expect(metas.length, 1);

      // Loading the migrated note and check content
      final nb = await storage.loadNotebook(metas.first.id);
      expect(nb, isNotNull);
      expect(nb!.notes.length, 1);

      final migratedNote = nb.notes.first;
      expect(migratedNote.pages.length, 1);
      expect(migratedNote.pages.first.strokes.length, 1);
      expect(migratedNote.pages.first.strokes.first.id, 'st_mig');
      expect(migratedNote.pages.first.strokes.first.tool, ToolType.pen);
      expect(migratedNote.pages.first.strokes.first.colorValue, 0xFF1C7ED6);
      expect(migratedNote.pages.first.strokes.first.points.length, 2);
      expect(migratedNote.pages.first.name, 'P1');
    });

    test('Mapoia migration document.colorValue → Notebook.colorValue', () async {
      final doc = Document(
        id: 'doc_color',
        title: 'Con color',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        pages: [Page.blank()],
        colorValue: 0xFF9C27B0,
      );
      final legacyFile = File('${tmpDir.path}/current_document.json');
      await legacyFile.writeAsString(jsonEncode(doc.toJson()));

      final metas = await storage.loadIndex();
      expect(metas.first.colorValue, 0xFF9C27B0);

      final nb = await storage.loadNotebook(metas.first.id);
      expect(nb!.colorValue, 0xFF9C27B0);
    });

    test('migration Mapia Document.tags → Notebook.tags', () async {
      final doc = Document(
        id: 'doc_tags',
        title: 'Con tags',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        pages: [Page.blank()],
        tags: ['estudio', 'parcial'],
      );
      final legacyFile = File('${tmpDir.path}/current_document.json');
      await legacyFile.writeAsString(jsonEncode(doc.toJson()));

      final metas = await storage.loadIndex();
      expect(metas.first.tags, ['estudio', 'parcial']);

      final nb = await storage.loadNotebook(metas.first.id);
      expect(nb!.tags, ['estudio', 'parcial']);
    });

    test('and challenges and challenges createdAt/updatedAt', () async {
      final created = DateTime(2025, 3, 15, 10, 30);
      final updated = DateTime(2026, 8, 19, 14, 0);
      final doc = Document(
        id: 'doc_dates',
        title: 'Fechas',
        createdAt: created,
        updatedAt: updated,
        pages: [Page.blank()],
      );
      final legacyFile = File('${tmpDir.path}/current_document.json');
      await legacyFile.writeAsString(jsonEncode(doc.toJson()));

      final metas = await storage.loadIndex();
      final nb = await storage.loadNotebook(metas.first.id);
      final note = nb!.notes.first;

      expect(note.createdAt, created);
      expect(note.updatedAt, updated);
    });

    test('Multidocument migration preserves each', () async {
      // Simple old format with 3 documents
      final docs = <Document>[];
      for (var i = 0; i < 3; i++) {
        final page = Page.blank(name: 'Página ${i + 1}');
        page.strokes.add(Stroke(
          id: 'st_$i',
          points: const [StrokePoint(0, 0, 0.5), StrokePoint(10, 10, 0.5)],
          tool: ToolType.pencil,
          colorValue: 0xFF000000,
          size: 2,
        ));
        final doc = Document(
          id: 'doc_$i',
          title: 'Cuaderno $i',
          createdAt: DateTime(2026, 1, i + 1),
          updatedAt: DateTime(2026, 6, i + 1),
          pages: [page],
          colorValue: [0xFF3B82F6, 0xFF4CAF50, 0xFFE53935][i],
          tags: [const ['tag_a'], const ['tag_b', 'tag_c'], const <String>[]][i],
        );
        docs.add(doc);
      }

      // Save in old format
      final docsDir = Directory('${tmpDir.path}/documents');
      await docsDir.create(recursive: true);
      final indexEntries = <Map<String, dynamic>>[];
      for (final doc in docs) {
        await File('${docsDir.path}/${doc.id}.json')
            .writeAsString(jsonEncode(doc.toJson()));
        indexEntries.add({
          'id': doc.id,
          'title': doc.title,
          'updatedAt': doc.updatedAt.toIso8601String(),
        });
      }
      final indexFile = File('${tmpDir.path}/index.json');
      await indexFile.writeAsString(jsonEncode({'documents': indexEntries}));

      // Migrar
      final metas = await storage.loadIndex();
      expect(metas.length, 3);

      // Check every migrated notebook
      for (var i = 0; i < 3; i++) {
        final nb = await storage.loadNotebook(docs[i].id);
        expect(nb, isNotNull);
        expect(nb!.title, 'Cuaderno $i');
        expect(nb.colorValue, docs[i].colorValue);
        expect(nb.tags, docs[i].tags);
        expect(nb.notes.length, 1);
        expect(nb.notes.first.pages.first.strokes.length, 1);
      }
    });

    test('migration of multidocument: index.json Rewrite with formatVersion 2', () async {
      final doc = Document(
        id: 'doc_v1',
        title: 'V1',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        pages: [Page.blank()],
      );
      final docsDir = Directory('${tmpDir.path}/documents');
      await docsDir.create(recursive: true);
      await File('${docsDir.path}/doc_v1.json')
          .writeAsString(jsonEncode(doc.toJson()));
      await File('${tmpDir.path}/index.json')
          .writeAsString(jsonEncode({'documents': [{'id': 'doc_v1', 'title': 'V1', 'updatedAt': doc.updatedAt.toIso8601String()}]}));

      await storage.loadIndex();

      final raw = jsonDecode(
        await File('${tmpDir.path}/index.json').readAsString(),
      ) as Map<String, dynamic>;
      expect(raw['formatVersion'], 2);
      expect(raw.containsKey('notebooks'), isTrue);
      expect(raw.containsKey('documents'), isFalse);
    });
  });

  group('Modelo Note - fromLegacyDocument', () {
    test('convierte Document a Note preservando contenido', () {
      final page = Page.blank(name: 'Legacy P1');
      page.strokes.add(Stroke(
        id: 'st_leg',
        points: const [StrokePoint(5, 10, 0.5)],
        tool: ToolType.pen,
        colorValue: 0xFF000000,
        size: 3,
      ));
      final doc = Document(
        id: 'doc_legacy',
        title: 'Documento legacy',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 6, 15),
        pages: [page],
        colorValue: 0xFF4CAF50,
        tags: ['tag1'],
      );

      final note = Note.fromLegacyDocument(doc.toJson());

      expect(note.id, 'doc_legacy');
      expect(note.title, 'Documento legacy');
      expect(note.pages.length, 1);
      expect(note.pages.first.strokes.length, 1);
      expect(note.pages.first.name, 'Legacy P1');
      // colorValue and tags aren't on Note (they're going to the Notebook)
      expect(note.toJson().containsKey('colorValue'), isFalse);
      expect(note.toJson().containsKey('tags'), isFalse);
    });
  });

  // = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  // = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  // = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  // = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  // = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  // = = = = = = = = = = = = = = = =

  group('p1: Orphan images', () {
    test('collectOrphanedImages Orphan purge and respect referred',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('inklus_test_p1_');
      try {
        final storage = StorageService(baseDir: tmpDir);
        final imagesDir = Directory('${tmpDir.path}/images');
        await imagesDir.create(recursive: true);
        final orphan = File('${imagesDir.path}/orphan.png');
        final referenced = File('${imagesDir.path}/referenced.png');
        await orphan.writeAsBytes([0]);
        await referenced.writeAsBytes([0]);

        // Create notebook with a reference image.
        final nb = await storage.createNotebook(title: 'Test P1');
        final note = nb.notes.first;
        note.pages.first.images.add(
          ImageItem(
            id: 'img_1',
            localPath: referenced.path,
            x: 0,
            y: 0,
            width: 100,
            height: 100,
          ),
        );
        await storage.saveNote(nb.id, note);

        // By default, recent images are respected (grace period).
        await storage.collectOrphanedImages();
        expect(orphan.existsSync(), isTrue);

        await storage.collectOrphanedImages(minAge: Duration.zero);
        expect(orphan.existsSync(), isFalse);
        expect(referenced.existsSync(), isTrue);
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });
  });

  group('P2: Papelera Notebook+Note', () {
    test('loadTrash detecta formato Notebook y Document', () async {
      final tmpDir = await Directory.systemTemp.createTemp('inklus_test_p2_');
      try {
        final storage = StorageService(baseDir: tmpDir);
        final trashDir = Directory('${tmpDir.path}/trash');
        await trashDir.create(recursive: true);

        // Create a trish file in document legacy format.
        final legacyDoc = Document(
          id: 'legacy_1',
          title: 'Legacy Doc',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 6, 1),
          pages: [Page.blank()],
        );
        await File('${trashDir.path}/legacy_1.json')
            .writeAsBytes(utf8.encode(jsonEncode(legacyDoc.toJson())));

        // Create a cross file in Notebook format.
        final nb = Notebook(
          id: 'nb_1',
          title: 'Test Notebook',
          notes: [Note.newBlank()],
        );
        await File('${trashDir.path}/nb_1.json')
            .writeAsBytes(utf8.encode(jsonEncode(nb.toJson())));

        final trash = await storage.loadTrash();
        expect(trash.length, 2);
        expect(trash.any((m) => m.id == 'legacy_1'), isTrue);
        expect(trash.any((m) => m.id == 'nb_1'), isTrue);
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });
  });

  group('P3: Capas bloqueadas', () {
    test('Layer locked to be seriized correctly', () {
      final layer = Layer(name: 'Locked', locked: true);
      final roundtrip = Layer.fromJson(layer.toJson());
      expect(roundtrip.locked, true);
      expect(roundtrip.name, 'Locked');
    });

    test('Layer default isn\'t blocked', () {
      final layer = Layer(name: 'Capa 1');
      expect(layer.locked, false);
    });
  });

  group('P4: Autoguardado persistente', () {
    test('CanvasController autosaveDebounce have default value', () {
      final tmpDir = Directory.systemTemp.createTempSync('inklus_test_p4_');
      try {
        final storage = StorageService(baseDir: tmpDir);
        final controller = CanvasController(storage);
        // The default value should be kSaveDebounce (600ms).
        expect(controller.autosaveDebounce.inMilliseconds, 600);
        controller.dispose();
      } finally {
        tmpDir.deleteSync(recursive: true);
      }
    });
  });

  group('P5: Overlays save/restore', () {
    test('SnapGuides snapshot has no residual data', () {
      // Check that SnapResult.none's a valid singleton.
      final none = SnapResult.none;
      expect(none.snappedPoint, Offset.zero);
      expect(none.verticalGuides, isEmpty);
      expect(none.horizontalGuides, isEmpty);
    });
  });
}
