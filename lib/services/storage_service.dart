// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import '../models/document.dart';
import '../models/note.dart';
import '../models/notebook.dart';
import '../models/page.dart';
import '../models/template.dart';
import '../models/id.dart';
import 'file_utils.dart';
import 'app_paths.dart';

/// Flow-free (with no pages / strokes)
class NotebookMeta {
  final String id;
  final String title;
  final DateTime updatedAt;

  /// Flow cover color (ARGB). null = without color.
  final int? colorValue;

  /// If activated, the notebook will be synchronized with Google Drive. null = true by default (for
  /// compatibility with old indexes).
  final bool? syncEnabled;

  /// Loretta's labels.
  final List<String> tags;

  /// Fold style (simple, circle, waves, dotes, lines, custom).
  final String coverStyle;

  /// Custom's custom photo path for cover (custom).
  final String? coverImagePath;

  /// Fold as a favorite (appears in Favorite Section).
  final bool favorite;

  const NotebookMeta({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.colorValue,
    this.syncEnabled,
    this.coverStyle = 'simple',
    this.coverImagePath,
    this.favorite = false,
    List<String>? tags,
  })  : tags = tags ?? const [];

  /// By default the synchronization is activated.
  bool get isSyncEnabled => syncEnabled ?? true;

  NotebookMeta copyWith({
    String? title,
    DateTime? updatedAt,
    int? colorValue,
    bool? syncEnabled,
    String? coverStyle,
    String? coverImagePath,
    bool clearCoverImage = false,
    List<String>? tags,
    bool? favorite,
  }) =>
      NotebookMeta(
        id: id,
        title: title ?? this.title,
        updatedAt: updatedAt ?? this.updatedAt,
        colorValue: colorValue ?? this.colorValue,
        syncEnabled: syncEnabled ?? this.syncEnabled,
        coverStyle: coverStyle ?? this.coverStyle,
        coverImagePath: clearCoverImage ? null : (coverImagePath ?? this.coverImagePath),
        tags: tags ?? this.tags,
        favorite: favorite ?? this.favorite,
      );

  factory NotebookMeta.fromJson(Map<String, dynamic> json) => NotebookMeta(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Sin título',
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
        colorValue: (json['color'] as num?)?.toInt(),
        syncEnabled: json['syncEnabled'] as bool?,
        coverStyle: json['coverStyle'] as String? ?? 'simple',
        coverImagePath: json['coverImagePath'] as String?,
        favorite: json['fav'] as bool? ?? false,
        tags: (json['tags'] as List? ?? [])
            .map((t) => t as String)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        if (colorValue != null) 'color': colorValue,
        if (syncEnabled != null) 'syncEnabled': syncEnabled,
        if (coverStyle != 'simple') 'coverStyle': coverStyle,
        if (coverImagePath != null) 'coverImagePath': coverImagePath,
        if (tags.isNotEmpty) 'tags': tags,
        if (favorite) 'fav': true,
      };
}

/// Local notebooks persistency (JSON in the app data folder).
///
/// Low structure `<appSupport>/inklus/`: - `index.json` been listed with all dateboards (sorted by
///   `updatedAt` That's what the library shows.
/// - `documents/<id>.json` The complete document (strokes, pages, etc.).
///
/// It's the main saving buffer: with unexpected closures or shortcuts, the strokes are never lost.
/// That's the same JSON that's replicated to Google Drive when there's an initial session.
class StorageService {
  static const _indexName = 'index.json';
  static const _documentsFolder = 'documents';
  static const _notebooksFolder = 'notebooks';
  static const _notesFolder = 'notes';
  static const _legacyFileName = 'current_document.json';
  static const _formatVersion = 2;

  /// Singleton's production instance. All widgets share the same instance so that the index remains
  /// synchronized.
  static final StorageService instance = StorageService._();

  StorageService._() : _baseDirOverride = null;

  /// Optional base directory (for tests) and if null, the information support of the app
  /// (`getApplicationSupportDirectory`).
  final Directory? _baseDirOverride;

  /// Test Building: allows you to inject a temporary directory.
  StorageService({Directory? baseDir}) : _baseDirOverride = baseDir;

  Future<Directory> _baseDir() async {
    if (_baseDirOverride != null) return _baseDirOverride;
    return AppPaths.root();
  }

  /// Retirement (`<appSupport>/inklus`or the Test).
  Future<Directory> baseDirectory() => _baseDir();

  Future<Directory> _docsDir(Directory base) async {
    final folder = Directory('${base.path}/$_documentsFolder');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<Directory> _notebooksDir(Directory base) async {
    final folder = Directory('${base.path}/$_notebooksFolder');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<Directory> _notesDir(Directory base) async {
    final folder = Directory('${base.path}/$_notesFolder');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<File> _indexFile(Directory base) async =>
      File('${base.path}/$_indexName');

  Future<File> _docFile(Directory base, String id) async {
    final docs = await _docsDir(base);
    return File('${docs.path}/$id.json');
  }

  Future<File> _notebookFile(Directory base, String id) async {
    final nbs = await _notebooksDir(base);
    return File('${nbs.path}/$id.json');
  }

  Future<File> _noteFile(Directory base, String id) async {
    final notes = await _notesDir(base);
    return File('${notes.path}/$id.json');
  }

  /// The old single document (migration only).
  Future<File> _legacyFile(Directory base) async =>
      File('${base.path}/$_legacyFileName');

  // -------------------------------------------------------------------------------------
  // ---------------------------------------------------------------------------------------------------
  // --- Index

  /// Serializes all the rectimates-modition-index writing to have them put up with (autosaved,
  /// saveNow) do not step on them.
  final SerialQueue _indexQueue = SerialQueue();

  /// Serializes the rectimates-modition-tipting `notebooks/<id>.json` (see [_editNotebook]).
  final SerialQueue _notebookQueue = SerialQueue();

  Future<List<NotebookMeta>> _readIndex(Directory base) async {
    final file = await _indexFile(base);
    if (!await file.exists()) return [];
    String raw;
    try {
      raw = await file.readAsString();
    } catch (e) {
      debugPrint('StorageService._readIndex (lectura): $e');
      return [];
    }
    if (raw.trim().isEmpty) return _recoverIndex(base, file);
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      // Intentar formato nuevo (v2) primero
      if (json['formatVersion'] == _formatVersion) {
        return (json['notebooks'] as List? ?? [])
            .map((m) => NotebookMeta.fromJson(m as Map<String, dynamic>))
            .toList();
      }
      // Formato antiguo: key 'documents'
      return (json['documents'] as List? ?? [])
          .map((m) => NotebookMeta.fromJson(m as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('StorageService._readIndex: índice corrupto ($e)');
      return _recoverIndex(base, file);
    }
  }

  /// The index is empty or corrupt: it's moved (`index.json.corrupt-<ts>`) and re-constructed from
  /// `notebooks/*.json` so that the library does not appear empty (and the next saved does not step
  /// on the rest).
  Future<List<NotebookMeta>> _recoverIndex(Directory base, File file) async {
    final nbDir = Directory('${base.path}/$_notebooksFolder');
    if (!await nbDir.exists()) return [];
    final metas = <NotebookMeta>[];
    await for (final entity in nbDir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final json =
            jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
        var meta = NotebookMeta.fromJson(json);
        if (!json.containsKey('updatedAt')) {
          meta = meta.copyWith(updatedAt: await entity.lastModified());
        }
        metas.add(meta);
      } catch (e) {
        debugPrint('StorageService._recoverIndex: ${entity.path}: $e');
      }
    }
    if (metas.isEmpty) return [];
    debugPrint(
      'StorageService: índice reconstruido con ${metas.length} cuaderno(s).',
    );
    try {
      await file.rename(
        '${file.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (_) {}
    await _writeIndex(base, metas);
    return metas;
  }

  Future<void> _writeIndex(Directory base, List<NotebookMeta> metas) async {
    final file = await _indexFile(base);
    await writeAtomic(
      file,
      jsonEncode({
        'formatVersion': _formatVersion,
        'notebooks': metas.map((m) => m.toJson()).toList(),
      }),
    );
  }

  /// Read, modify and rewrite the index with a serialised form.
  Future<void> _updateIndex(
    Directory base,
    void Function(List<NotebookMeta> metas) mutate,
  ) {
    return _indexQueue.run(() async {
      final metas = await _readIndex(base);
      mutate(metas);
      await _writeIndex(base, metas);
    });
  }

  /// List the notebooks put away, ordered by `updatedAt` That's how I get back.
  ///
  /// At first his performance his old `current_document.json` The new format if the index does not
  /// exist.
  Future<List<NotebookMeta>> loadIndex() async {
    final base = await _baseDir();
    var metas = await _readIndex(base);

    // If the index's empty, try to migrate legacy (current_document.json)
    if (metas.isEmpty) {
      final migrated = await _migrateLegacy(base);
      if (migrated != null) metas = [migrated];
    }

    // Detect old format (without formatVersion or with key 'documents') and migrate to the new
    // format (Notebook + Note, key 'notebooks')
    if (metas.isNotEmpty) {
      final file = await _indexFile(base);
      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          if (json['formatVersion'] != _formatVersion) {
            debugPrint('StorageService: detectado formato antiguo, migrando...');
            metas = await _migrateToNotebookFormat(base);
          }
        }
      }
    }

    metas.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return metas;
  }

  /// Become old `current_document.json` (single document) in an indexed notebook. Returns the
  /// migrated goal or null if there was nothing.
  Future<NotebookMeta?> _migrateLegacy(Directory base) async {
    final legacy = await _legacyFile(base);
    if (!await legacy.exists()) return null;
    try {
      final raw = await legacy.readAsString();
      if (raw.trim().isEmpty) return null;
      final doc = Document.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final meta = await _migrateDocumentToNotebook(base, doc);
      // We have been eliminating legacy so that migration does not recur.
      await legacy.delete();
      return meta;
    } catch (e) {
      debugPrint('StorageService._migrateLegacy: $e');
      return null;
    }
  }

  /// It migrates a flat document to the new Notebook + Note format.
  ///
  /// ** explicit Mapping ** (documented at A3 Roadma): - `Document.colorValue` →
  /// `Notebook.colorValue` - `Document.tags` → `Notebook.tags` - The rest of the document (pages,
  /// title, datas) goes intact to the note.
  ///
  /// Creates: - `notebooks/<id>.json` ) Notebook with metadata and list of noteIds -
  /// `notes/<noteId>.json` Note with the contents of the document
  Future<NotebookMeta> _migrateDocumentToNotebook(
    Directory base,
    Document doc,
  ) async {
    final notesDir = await _notesDir(base);
    final notebooksDir = await _notebooksDir(base);

    // 1. To create Note from document (intact content)
    final noteId = 'note_${doc.id}';
    final note = Note(
      id: noteId,
      title: doc.title,
      createdAt: doc.createdAt,
      updatedAt: doc.updatedAt,
      pages: doc.pages,
    );
    final noteFile = File('${notesDir.path}/$noteId.json');
    await writeAtomic(noteFile, jsonEncode(note.toJson()));

    // 2. Create Notebook with colorValue and tags of the document
    final notebook = Notebook(
      id: doc.id,
      title: doc.title,
      colorValue: doc.colorValue,
      tags: List<String>.from(doc.tags),
      notes: [note],
    );
    final nbFile = File('${notebooksDir.path}/${notebook.id}.json');
    await writeAtomic(nbFile, jsonEncode(notebook.toJson()));

    // 3. Rewrite target for index
    return NotebookMeta(
      id: notebook.id,
      title: notebook.title,
      updatedAt: notebook.updatedAt,
      colorValue: notebook.colorValue,
      tags: notebook.tags,
    );
  }

  /// It migrates all the Documents from old (key 'documents') to new (notebook + note, key
  /// 'notebooks') format.
  ///
  /// It runs once once once once a index.json without formatVersion or with formatVersion < 2.
  Future<List<NotebookMeta>> _migrateToNotebookFormat(
    Directory base,
  ) async {
    // 1. Read old index (key 'documents')
    final file = await _indexFile(base);
    if (!await file.exists()) return [];
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return [];
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final oldDocs = json['documents'] as List? ?? [];
    if (oldDocs.isEmpty) return [];

    debugPrint(
      'StorageService: migrando ${oldDocs.length} documento(s) '
      'al formato Notebook+Note...',
    );

    // 2. For each document, create Notebook + Note
    final newMetas = <NotebookMeta>[];
    final docsDir = await _docsDir(base);

    for (final metaJson in oldDocs) {
      final meta = NotebookMeta.fromJson(metaJson as Map<String, dynamic>);
      final docFile = File('${docsDir.path}/${meta.id}.json');
      if (!await docFile.exists()) continue;

      try {
        final docRaw = await docFile.readAsString();
        if (docRaw.trim().isEmpty) continue;
        final doc = Document.fromJson(
          jsonDecode(docRaw) as Map<String, dynamic>,
        );
        final newMeta = await _migrateDocumentToNotebook(base, doc);
        newMetas.add(newMeta);
      } catch (e) {
        debugPrint('StorageService._migrateToNotebookFormat: $e');
      }
    }

    // 3. Rewrite Index in New Formatting
    await _writeIndex(base, newMetas);

    debugPrint(
      'StorageService: migración completada. '
      '${newMetas.length} notebook(s) creado(s).',
    );

    return newMetas;
  }

  // ------------------------------------------------------------------------------------- CRUD
  // document
  // ---------------------------------------------------------------------------------------------------
  // ---

  /// Loan a complete document per id, or null if it doesn't exist.
  Future<Document?> load(String id) async {
    final base = await _baseDir();
    final file = await _docFile(base, id);
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      return Document.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      // We never let a corrupt JSON break up his app.
      debugPrint('StorageService.load: $e');
      return null;
    }
  }

  /// Save (or update) a document: write `documents/<id>.json` and refresh the index. Returns the
  /// target of the updated index.
  Future<NotebookMeta> save(Document document) async {
    final base = await _baseDir();
    final file = await _docFile(base, document.id);
    await writeAtomic(file, jsonEncode(document.toJson()));

    final meta = NotebookMeta(
      id: document.id,
      title: document.title,
      updatedAt: document.updatedAt,
      colorValue: document.colorValue,
      tags: document.tags,
    );
    await _updateIndex(base, (metas) {
      metas.removeWhere((m) => m.id == document.id);
      metas.add(meta);
    });
    return meta;
  }

  /// Create a new blank notebook and put it back. If available [template]The first page uses that
  /// template.
  Future<Document> create({String? title, PageTemplate? template}) async {
    final doc = Document.newBlank(title: title);
    if (template != null && doc.pages.isNotEmpty) {
      doc.pages.first.template = template;
    }
    await save(doc);
    return doc;
  }

  /// Rewrite a notebook (updates document and index).
  Future<void> rename(String id, String title) async {
    final doc = await load(id);
    if (doc == null) return;
    if (title.trim().isEmpty || title.trim() == doc.title) return;
    doc.title = title.trim();
    doc.updatedAt = DateTime.now();
    await save(doc);
  }

  /// He puts a cover color up to a notebook.
  Future<void> setColor(String id, int? colorValue) async {
    final doc = await load(id);
    if (doc == null) return;
    doc.colorValue = colorValue;
    doc.updatedAt = DateTime.now();
    await save(doc);
  }

  /// He lays out the labels of a notebook.
  Future<void> setTags(String id, List<String> tags) async {
    final doc = await load(id);
    if (doc == null) return;
    doc.tags = tags;
    doc.updatedAt = DateTime.now();
    await save(doc);
  }

  /// Add a label to a notebook (without duplication).
  Future<void> addTag(String id, String tag) async {
    final doc = await load(id);
    if (doc == null) return;
    if (!doc.tags.contains(tag)) {
      doc.tags.add(tag);
      doc.updatedAt = DateTime.now();
      await save(doc);
    }
  }

  /// It removes a label from a notebook.
  Future<void> removeTag(String id, String tag) async {
    final doc = await load(id);
    if (doc == null) return;
    if (doc.tags.remove(tag)) {
      doc.updatedAt = DateTime.now();
      await save(doc);
    }
  }

  /// Returns all unique labels used in all notebooks.
  Future<List<String>> allTags() async {
    final metas = await loadIndex();
    final tags = <String>{};
    for (final m in metas) {
      tags.addAll(m.tags);
    }
    return tags.toList()..sort();
  }

  /// It activates or deactivates the synchronization of a notebook with Google Drive.
  Future<void> setSyncEnabled(String id, bool enabled) async {
    final base = await _baseDir();
    await _updateIndex(base, (metas) {
      final idx = metas.indexWhere((m) => m.id == id);
      if (idx < 0) return;
      metas[idx] = metas[idx].copyWith(syncEnabled: enabled);
    });
  }

  /// Fold / uncover a notebook as a favorite (only play the index).
  Future<void> setFavorite(String id, bool favorite) async {
    final base = await _baseDir();
    await _updateIndex(base, (metas) {
      final idx = metas.indexWhere((m) => m.id == id);
      if (idx >= 0) metas[idx] = metas[idx].copyWith(favorite: favorite);
    });
  }

  /// Double a notebook with a new and title id... (copies).
  Future<Document> duplicate(String id) async {
    final doc = await load(id);
    if (doc == null) throw StateError('Notebook not found: $id');
    // RoundStrip JSON = profound copies (strokes, pages, templates).
    final copy = Document(
      id: newId('doc'),
      title: '${doc.title} (copia)',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      pages: Document.fromJson(doc.toJson()).pages,
      colorValue: doc.colorValue,
    );
    await save(copy);
    return copy;
  }

  /// He removes a notebook by moving him to his bin.
  Future<void> delete(String id) async {
    final base = await _baseDir();
    final file = await _docFile(base, id);
    if (!await file.exists()) {
      // I was just at the index, get them out.
      await _updateIndex(base, (metas) => metas.removeWhere((m) => m.id == id));
      return;
    }
    // To move to trish folder to get back.
    final trashDir = Directory('${base.path}/trash');
    if (!await trashDir.exists()) await trashDir.create(recursive: true);
    final trashFile = File('${trashDir.path}/$id.json');
    await file.copy(trashFile.path);
    await file.delete();
    await _updateIndex(base, (metas) => metas.removeWhere((m) => m.id == id));
  }

  // ------------------------------------------------------------------------------------- CRUD from
  // Notebooks (new v2 format)
  // -----------------------------------------------------------------------------------------------------------------------------------
  // ---

  /// Loan a complete Notebook for id, including his Notes.
  Future<Notebook?> loadNotebook(String id) async {
    final base = await _baseDir();
    final file = await _notebookFile(base, id);
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;

      // Loading referred Notes by noteIds
      final noteIds = (json['noteIds'] as List? ?? [])
          .map((e) => e as String)
          .toList();
      final notes = <Note>[];
      for (final nid in noteIds) {
        final note = await loadNote(nid);
        if (note != null) notes.add(note);
      }

      return Notebook.fromJson(json, loadedNotes: notes);
    } catch (e) {
      debugPrint('StorageService.loadNotebook: $e');
      return null;
    }
  }

  /// Save a Notebook: writes `notebooks/<id>.json` + every individual note.
  Future<void> saveNotebook(Notebook notebook) async {
    final base = await _baseDir();

    // Save Each Note
    for (final note in notebook.notes) {
      await _saveNoteRaw(base, note);
    }

    // Save the Notebook (only IDs, non-note content) and at the same tail as [_editNotebook] so as
    // to avoid passing an issue currently under way.
    final file = await _notebookFile(base, notebook.id);
    await _notebookQueue.run(
      () => writeAtomic(file, jsonEncode(notebook.toJson())),
    );

    // Updating Index (concurrently) syncEnabled and its previous target).
    await _updateIndex(base, (metas) {
      final prev = metas.where((m) => m.id == notebook.id).firstOrNull;
      metas.removeWhere((m) => m.id == notebook.id);
      metas.add(NotebookMeta(
        id: notebook.id,
        title: notebook.title,
        updatedAt: notebook.updatedAt,
        colorValue: notebook.colorValue,
        syncEnabled: prev?.syncEnabled,
        favorite: prev?.favorite ?? false,
        coverStyle: notebook.coverStyle,
        coverImagePath: notebook.coverImagePath,
        tags: notebook.tags,
      ));
    });
  }

  /// Save only a note (without touching the notebook or index). The big notes are encoded into
  /// another isolate (see [writeJsonAtomic]).
  Future<void> _saveNoteRaw(Directory base, Note note) async {
    final file = await _noteFile(base, note.id);
    // toJson() here: consistent snapshot even if the canvas keeps changing the page while it's been
    // written.
    await writeJsonAtomic(
      file,
      note.toJson(),
      background: _pointCount(note) > kBackgroundSavePoints,
    );
  }

  /// A note's pits (approaches the size of your JSON without encoding).
  static int _pointCount(Note note) {
    var n = 0;
    for (final page in note.pages) {
      for (final s in page.strokes) {
        n += s.points.length;
      }
    }
    return n;
  }

  /// Modify only `notebooks/<id>.json` (title, color, labels or `noteIds`) and its entry from the
  /// index, ** without reading or rewriting the notes **: rename or add an O note (notebook
  /// size).
  ///
  /// [mutate] He gets JSON from his notebook and if his bad name's back, nothing's been written
  /// with. [touch] The date of the notebook in the index goes to "now." It returns to his fault if
  /// his notebook does not exist or [mutate] He's been cancelled.
  Future<bool> _editNotebook(
    String id,
    bool Function(Map<String, dynamic> json) mutate, {
    bool touch = false,
  }) async {
    final base = await _baseDir();
    final file = await _notebookFile(base, id);
    final changed = await _notebookQueue.run(() async {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (!mutate(json)) return null;
      await writeAtomic(file, jsonEncode(json));
      return json;
    });
    if (changed == null) return false;
    await _updateIndex(base, (metas) {
      final idx = metas.indexWhere((m) => m.id == id);
      if (idx < 0) return;
      final prev = metas[idx];
      metas[idx] = NotebookMeta(
        id: id,
        title: changed['title'] as String? ?? prev.title,
        updatedAt: touch ? DateTime.now() : prev.updatedAt,
        colorValue: (changed['color'] as num?)?.toInt(),
        syncEnabled: prev.syncEnabled,
        favorite: prev.favorite,
        coverStyle: prev.coverStyle,
        coverImagePath: prev.coverImagePath,
        tags: (changed['tags'] as List? ?? const [])
            .map((t) => t as String)
            .toList(),
      );
    });
    return true;
  }

  static List<String> _noteIdsOf(Map<String, dynamic> json) =>
      (json['noteIds'] as List? ?? const []).map((e) => e as String).toList();

  /// Create a new Notebook with a blank Note.
  Future<Notebook> createNotebook({
    String? title,
    int? colorValue,
    String coverStyle = 'simple',
    String? coverImagePath,
    List<String>? tags,
    PageTemplate? template,
    List<Page>? pages,
  }) async {
    final note = Note.newBlank();
    if (pages != null && pages.isNotEmpty) {
      note.pages
        ..clear()
        ..addAll(pages);
    } else if (template != null && note.pages.isNotEmpty) {
      note.pages.first.template = template;
    }
    final notebook = Notebook(
      id: newId('nb'),
      title: title ?? 'Mi cuaderno',
      colorValue: colorValue,
      coverStyle: coverStyle,
      coverImagePath: coverImagePath,
      tags: tags,
      notes: [note],
    );
    await saveNotebook(notebook);
    return notebook;
  }

  /// Relaunch a Notebook.
  Future<void> renameNotebook(String id, String title) async {
    if (title.trim().isEmpty) return;
    await _editNotebook(id, (json) {
      json['title'] = title.trim();
      return true;
    });
  }

  /// Assign a cover color to a Notebook.
  Future<void> setNotebookColor(String id, int? colorValue) async {
    await _editNotebook(id, (json) {
      if (colorValue == null) {
        json.remove('color');
      } else {
        json['color'] = colorValue;
      }
      return true;
    });
  }

  /// It lays out the labels of a Notebook.
  Future<void> setNotebookTags(String id, List<String> tags) async {
    await _editNotebook(id, (json) {
      if (tags.isEmpty) {
        json.remove('tags');
      } else {
        json['tags'] = List<String>.from(tags);
      }
      return true;
    });
  }

  /// Double a notebook with new id, title... and a profound copy of all his Notes.
  Future<Notebook> duplicateNotebook(String id) async {
    final nb = await loadNotebook(id);
    if (nb == null) throw StateError('Notebook not found: $id');

    // A profound copy of each Note using JSON RoundStrip
    final newNotes = <Note>[];
    for (final note in nb.notes) {
      final copy = Note.fromJson(
        jsonDecode(jsonEncode(note.toJson())) as Map<String, dynamic>,
      );
      // Assign new IDs to avoid collisions
      final newNote = Note(
        id: newId('note'),
        title: copy.title,
        createdAt: copy.createdAt,
        updatedAt: copy.updatedAt,
        pages: copy.pages,
      );
      newNotes.add(newNote);
    }

    final newNb = Notebook(
      id: newId('nb'),
      title: '${nb.title} (copia)',
      colorValue: nb.colorValue,
      tags: List<String>.from(nb.tags),
      notes: newNotes,
    );
    await saveNotebook(newNb);
    return newNb;
  }

  /// Eliminates a Notebook and all its Notes (by moving to the bin).
  Future<void> deleteNotebook(String id) async {
    final base = await _baseDir();
    final nbFile = await _notebookFile(base, id);

    // Collect noteIds before disposal
    List<String> noteIds = [];
    if (await nbFile.exists()) {
      try {
        final raw = await nbFile.readAsString();
        if (raw.trim().isNotEmpty) {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          noteIds = (json['noteIds'] as List? ?? [])
              .map((e) => e as String)
              .toList();
        }
      } catch (e) {
        debugPrint('StorageService.deleteNotebook: $e');
      }
    }

    // To move every note and then the notebook (with the date of deletion) to the bin. The notes
    // have no mark: they belong to the notebook.
    for (final nid in noteIds) {
      await _moveToTrash(base, await _noteFile(base, nid), nid);
    }
    await _moveToTrash(base, nbFile, id, marker: const {});

    // Remove from Index
    await _updateIndex(base, (metas) => metas.removeWhere((m) => m.id == id));

    // Clean orphan images onto background (does not block the return).
    unawaited(collectOrphanedImages());
  }

  // ------------------------------------------------------------------------------------- Flow CRUD
  // (inside a Notebook)
  // -----------------------------------------------------------------------------------------------------------------------------------
  // ---

  /// Loan an an individual note per id, or null if it doesn't exist.
  Future<Note?> loadNote(String id) async {
    final base = await _baseDir();
    final file = await _noteFile(base, id);
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      return Note.fromJson(await decodeJsonAsync(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('StorageService.loadNote: $e');
      return null;
    }
  }

  /// Save a Note (update your file + updatedAt of the Notebook father).
  ///
  /// with [touch] (local edition) the note goes to date "now" and without it his (restored copies
  /// of Drive: otherwise they would appear more new than the original and gain the
  /// last-write-wines).
  Future<void> saveNote(String notebookId, Note note, {bool touch = true}) async {
    final base = await _baseDir();
    // Touch () Before write: The file should have been saved (last-write-awins and "Recent").
    if (touch) note.touch();
    await _saveNoteRaw(base, note);

    // Updating updatedAt from the Notebook in the Index
    await _updateIndex(base, (metas) {
      final idx = metas.indexWhere((m) => m.id == notebookId);
      if (idx >= 0) {
        metas[idx] = metas[idx].copyWith(updatedAt: DateTime.now());
      }
    });
  }

  /// It creates a new Note within a Notebook.
  Future<Note> createNote(
    String notebookId, {
    String? title,
    PageTemplate? template,
  }) async {
    final note = Note.newBlank(title: title);
    if (template != null && note.pages.isNotEmpty) {
      note.pages.first.template = template;
    }
    await _saveNoteRaw(await _baseDir(), note);
    final ok = await _editNotebook(notebookId, (json) {
      json['noteIds'] = [..._noteIdsOf(json), note.id];
      return true;
    }, touch: true);
    if (!ok) {
      await _deleteNoteFile(note.id);
      throw StateError('Notebook not found: $notebookId');
    }
    return note;
  }

  /// Save [note] as (retains its date) and adds it to [notebookId] To get Drive's notes back in his
  /// notebook.
  Future<void> attachNote(String notebookId, Note note) async {
    await _saveNoteRaw(await _baseDir(), note);
    await _editNotebook(notebookId, (json) {
      final ids = _noteIdsOf(json);
      if (ids.contains(note.id)) return false;
      json['noteIds'] = [...ids, note.id];
      return true;
    }, touch: false);
  }

  /// Renews a note.
  Future<void> renameNote(
    String notebookId,
    String noteId,
    String title,
  ) async {
    if (title.trim().isEmpty) return;
    final note = await loadNote(noteId);
    if (note == null) return;
    note.title = title.trim();
    await saveNote(notebookId, note);
  }

  /// removes a Note from a Notebook (to the bin).
  Future<void> deleteNote(String notebookId, String noteId) async {
    final base = await _baseDir();
    // Remove from the list (never last note).
    String? notebookTitle;
    final removed = await _editNotebook(notebookId, (json) {
      final ids = _noteIdsOf(json);
      if (ids.length <= 1 || !ids.remove(noteId)) return false;
      json['noteIds'] = ids;
      notebookTitle = json['title'] as String?;
      return true;
    }, touch: true);
    if (!removed) return;

    // To the bin and to remember what notebook she came from (to give her back).
    await _moveToTrash(base, await _noteFile(base, noteId), noteId, marker: {
      'notebookId': notebookId,
      'notebookTitle': ?notebookTitle,
    });

    // Clean orphan images up background.
    unawaited(collectOrphanedImages());
  }

  /// Double a Note into the same Notebook.
  Future<Note> duplicateNote(
    String notebookId,
    String noteId,
  ) async {
    final original = await loadNote(noteId);
    if (original == null) throw StateError('Note not found: $noteId');

    // Deep copies with JSON Roundride
    final copy = Note.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );
    final newNote = Note(
      id: newId('note'),
      title: '${copy.title} (copia)',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      pages: copy.pages,
    );

    await _saveNoteRaw(await _baseDir(), newNote);
    // Insert after original
    final ok = await _editNotebook(notebookId, (json) {
      final ids = _noteIdsOf(json);
      final idx = ids.indexOf(noteId);
      ids.insert(idx < 0 ? ids.length : idx + 1, newNote.id);
      json['noteIds'] = ids;
      return true;
    }, touch: true);
    if (!ok) {
      await _deleteNoteFile(newNote.id);
      throw StateError('Notebook not found: $notebookId');
    }
    return newNote;
  }

  /// Borra `notes/<id>.json` (Undo a newly created note if his notebook doesn't exist).
  Future<void> _deleteNoteFile(String id) async {
    final file = await _noteFile(await _baseDir(), id);
    if (await file.exists()) await file.delete();
  }

  // -------------------------------------------------------------------------
  // Papelera
  // -------------------------------------------------------------------------

  /// Key with the purging metadata inside a JSON bin (`deletedAt` and, in loose notes,
  /// `notebookId`/`notebookTitle`).
  static const _trashKey = '_trash';

  /// Days an item passes into the bin before it's erased itself.
  static const trashRetention = Duration(days: 30);

  Directory _trashDir(Directory base) => Directory('${base.path}/trash');

  /// Move [src] a `trash/<id>.json`with. [marker] The tiptoat metadata (+) are added `deletedAt`)
  /// to JSON, without him moves as well as.
  Future<void> _moveToTrash(
    Directory base,
    File src,
    String id, {
    Map<String, dynamic>? marker,
  }) async {
    if (!await src.exists()) return;
    final dest = File('${_trashDir(base).path}/$id.json');
    if (marker == null) {
      await dest.parent.create(recursive: true);
      await src.copy(dest.path);
    } else {
      final json = jsonDecode(await src.readAsString()) as Map<String, dynamic>;
      json[_trashKey] = {
        ...marker,
        'deletedAt': DateTime.now().toIso8601String(),
      };
      await writeAtomic(dest, jsonEncode(json));
    }
    await src.delete();
  }

  /// JSON of each bin file (id → contents). Unlegible ones are omitted.
  Future<Map<String, (File, Map<String, dynamic>)>> _readTrash(Directory base) async {
    final dir = _trashDir(base);
    final result = <String, (File, Map<String, dynamic>)>{};
    if (!await dir.exists()) return result;
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final raw = await entity.readAsString();
        if (raw.trim().isEmpty) continue;
        final id = entity.uri.pathSegments.last.replaceAll('.json', '');
        result[id] = (entity, jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('StorageService._readTrash: ${entity.path}: $e');
      }
    }
    return result;
  }

  /// List the bin (most recent purptitir first): notebooks, loose notes and legacy documents. The
  /// notes from a purptised notebooks go inside their entrance, do not release. [trashRetention]
  /// and will definitely be deleted as listed.
  Future<List<TrashEntry>> loadTrash() async {
    final base = await _baseDir();
    final files = await _readTrash(base);
    final owned = <String>{
      for (final (_, json) in files.values)
        if (json.containsKey('noteIds')) ..._noteIdsOf(json),
    };
    final entries = <TrashEntry>[];
    final expired = <String>[];
    final now = DateTime.now();
    for (final MapEntry(key: id, value: (file, json)) in files.entries) {
      if (owned.contains(id)) continue;
      final marker = json[_trashKey] as Map<String, dynamic>?;
      final deletedAt =
          DateTime.tryParse(marker?['deletedAt'] as String? ?? '') ??
              await file.lastModified();
      if (now.difference(deletedAt) > trashRetention) {
        expired.add(id);
        continue;
      }
      if (json.containsKey('noteIds')) {
        entries.add(TrashEntry(
          id: id,
          kind: TrashKind.notebook,
          title: json['title'] as String? ?? 'Cuaderno',
          deletedAt: deletedAt,
          colorValue: (json['color'] as num?)?.toInt(),
          noteCount: _noteIdsOf(json).length,
        ));
      } else if (marker?['notebookId'] != null || id.startsWith('note')) {
        entries.add(TrashEntry(
          id: id,
          kind: TrashKind.note,
          title: json['title'] as String? ?? 'Nota',
          deletedAt: deletedAt,
          notebookId: marker?['notebookId'] as String?,
          notebookTitle: marker?['notebookTitle'] as String?,
        ));
      } else {
        final doc = Document.fromJson(json);
        entries.add(TrashEntry(
          id: id,
          kind: TrashKind.legacyDocument,
          title: doc.title,
          deletedAt: deletedAt,
          colorValue: doc.colorValue,
        ));
      }
    }
    for (final id in expired) {
      await _purgeTrashFiles(base, files, id);
    }
    if (expired.isNotEmpty) unawaited(collectOrphanedImages());
    entries.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return entries;
  }

  /// Returns an item from the bin: - ** notebook **: back with all his notes; - ** note release
  /// **: back to his notebook if it still exists, if not, to a
  ///   new notebook with the name of the original
  /// - ** document legacy **: as before (old format).
  Future<void> restoreFromTrash(String id) async {
    final base = await _baseDir();
    final files = await _readTrash(base);
    final hit = files[id];
    if (hit == null) return;
    final (trashFile, json) = hit;
    final marker = json.remove(_trashKey) as Map<String, dynamic>?;

    if (json.containsKey('noteIds')) {
      final notesDir = await _notesDir(base);
      for (final nid in _noteIdsOf(json)) {
        final noteTrash = files[nid]?.$1;
        if (noteTrash == null) continue;
        await noteTrash.copy('${notesDir.path}/$nid.json');
        await noteTrash.delete();
      }
      await writeAtomic(await _notebookFile(base, id), jsonEncode(json));
      await trashFile.delete();
      final nb = await loadNotebook(id);
      if (nb != null) {
        await _updateIndex(base, (metas) {
          metas.removeWhere((m) => m.id == nb.id);
          metas.add(NotebookMeta(
            id: nb.id,
            title: nb.title,
            updatedAt: nb.updatedAt,
            colorValue: nb.colorValue,
            coverStyle: nb.coverStyle,
            coverImagePath: nb.coverImagePath,
            tags: nb.tags,
          ));
        });
      }
    } else if (marker?['notebookId'] != null || id.startsWith('note')) {
      final note = Note.fromJson(json);
      final notebookId = marker?['notebookId'] as String?;
      var restored = false;
      if (notebookId != null) {
        await _saveNoteRaw(base, note);
        restored = await _editNotebook(notebookId, (nb) {
          nb['noteIds'] = [..._noteIdsOf(nb), note.id];
          return true;
        }, touch: true);
        if (!restored) await _deleteNoteFile(note.id);
      }
      if (!restored) {
        await saveNotebook(Notebook(
          id: newId('nb'),
          title: marker?['notebookTitle'] as String? ?? 'Notas recuperadas',
          notes: [note],
        ));
      }
      await trashFile.delete();
    } else {
      // ---- Formato Document legacy ----
      final docs = await _docsDir(base);
      await writeAtomic(File('${docs.path}/$id.json'), jsonEncode(json));
      await trashFile.delete();
      final doc = await load(id);
      if (doc != null) await save(doc);
    }
  }

  /// It removes an item from the bin (a notebook with its notes).
  Future<void> purgeFromTrash(String id) async {
    final base = await _baseDir();
    await _purgeTrashFiles(base, await _readTrash(base), id);
    unawaited(collectOrphanedImages());
  }

  Future<void> _purgeTrashFiles(
    Directory base,
    Map<String, (File, Map<String, dynamic>)> files,
    String id,
  ) async {
    final hit = files[id];
    if (hit == null) return;
    final (file, json) = hit;
    for (final nid in _noteIdsOf(json)) {
      final noteFile = files[nid]?.$1;
      if (noteFile != null && await noteFile.exists()) await noteFile.delete();
    }
    if (await file.exists()) await file.delete();
  }

  /// Empty all the bin (definitely removes everything).
  Future<void> emptyTrash() async {
    final base = await _baseDir();
    final trashDir = _trashDir(base);
    if (await trashDir.exists()) await trashDir.delete(recursive: true);
    // Clean up orphan images.
    unawaited(collectOrphanedImages());
  }

  // ------------------------------------------------------------------------------------- Full
  // local backup (all notebooks in an ZIP)
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  static const _backupManifest = 'backup.json';
  static const _backupVersion = 2;

  /// Folds included in complete backup.
  static const _backupFolders = [
    'audio',
    _notebooksFolder,
    _notesFolder,
    _documentsFolder,
    'images',
    'restored', // Images restored from .inklus archives or Drive.
    'pdf_imports',
    'templates',
    'trash',
  ];

  /// Loose user data files included in the backup (search index No: regains).
  static const _backupRootFiles = [
    'reminders.json',
    'stats.json',
    'calendar_links.json',
  ];

  /// Exports all notebooks and images into a single ZIP.
  ///
  /// ZIP structure: - `backup.json` Retirement (version + original base path, for
  ///   remaping absolute photo routes while restoring to another computer).
  /// - `index.json` The index of all notebooks. `notebooks/<id>.json`, `notes/<id>.json` Reg.
  /// `documents/<id>.json` ) legacy format (if any). `images/<path>` Reg. `trash/<id>.json` -
  /// Paper.
  Future<Uint8List> exportFullBackup() async {
    final base = await _baseDir();
    final files = <String, Uint8List>{};

    final manifest = utf8.encode(jsonEncode({
      'backupVersion': _backupVersion,
      'basePath': base.path,
      'createdAt': DateTime.now().toIso8601String(),
    }));
    files[_backupManifest] = Uint8List.fromList(manifest);

    final indexFile = await _indexFile(base);
    if (await indexFile.exists()) {
      files[_indexName] = await indexFile.readAsBytes();
    }

    for (final name in _backupRootFiles) {
      final f = File('${base.path}/$name');
      if (await f.exists()) files[name] = await f.readAsBytes();
    }

    for (final folder in _backupFolders) {
      final dir = Directory('${base.path}/$folder');
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(recursive: true)) {
        if (entity is! File || entity.path.contains('.tmp-')) continue;
        final relative = entity.path.substring(base.path.length + 1);
        files[relative] = await entity.readAsBytes();
      }
    }

    // The ZIP compression is pure CPU: outside the UI thread.
    return Isolate.run(() {
      final archive = Archive();
      files.forEach((name, bytes) {
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
      });
      return Uint8List.fromList(ZipEncoder().encode(archive));
    });
  }

  /// Exports complete backup (ZIP exported by [exportFullBackup]).
  ///
  /// ** Fusiona ** with what's available: backup notebooks are added or replaced with the same id
  /// and other local notebooks are preserved. Inputs with unsafe routes (`..`That's true.
  ///
  /// Returns the number of restored notebooks.
  Future<int> importFullBackup(Uint8List zipBytes) async {
    final entries = await Isolate.run(() {
      final archive = ZipDecoder().decodeBytes(zipBytes);
      return {
        for (final f in archive)
          if (f.isFile) f.name: Uint8List.fromList(f.content as List<int>),
      };
    });
    final base = await _baseDir();

    // Base path of the original equipment (to re-map photo routes).
    String? oldBase;
    final manifestBytes = entries[_backupManifest];
    if (manifestBytes != null) {
      try {
        final m = jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
        oldBase = m['basePath'] as String?;
      } catch (e) {
        debugPrint('StorageService.importFullBackup: manifiesto inválido: $e');
      }
    }

    Uint8List remap(Uint8List data) {
      if (oldBase == null || oldBase == base.path) return data;
      // The routes are saved as JSON strings: the prefix is replaced both as literal and as escaped
      // (`\/`).
      final text = utf8
          .decode(data)
          .replaceAll(oldBase, base.path)
          .replaceAll(
            oldBase.replaceAll('/', r'\/'),
            base.path.replaceAll('/', r'\/'),
          );
      return Uint8List.fromList(utf8.encode(text));
    }

    final legacyDocIds = <String>[];
    for (final entry in entries.entries) {
      final name = entry.key;
      if (name == _backupManifest || name == _indexName) continue;
      final top = name.split('/').first;
      if (!_backupFolders.contains(top) && !_backupRootFiles.contains(name)) {
        continue;
      }
      final outPath = safeJoin(base.path, name);
      if (outPath == null) {
        debugPrint('StorageService.importFullBackup: ruta insegura ignorada: $name');
        continue;
      }
      final isJson = name.endsWith('.json') &&
          top != 'images' &&
          top != 'restored' &&
          top != 'pdf_imports';
      await writeAtomic(File(outPath), isJson ? remap(entry.value) : entry.value);
      if (top == _documentsFolder && name.endsWith('.json')) {
        legacyDocIds.add(name.split('/').last.replaceAll('.json', ''));
      }
    }

    // Rebuild targets from backup index.
    final restored = <NotebookMeta>[];
    final indexBytes = entries[_indexName];
    var isLegacyIndex = indexBytes == null;
    if (indexBytes != null) {
      try {
        final json = jsonDecode(utf8.decode(remap(indexBytes)))
            as Map<String, dynamic>;
        if (json['formatVersion'] == _formatVersion) {
          restored.addAll((json['notebooks'] as List? ?? [])
              .map((m) => NotebookMeta.fromJson(m as Map<String, dynamic>)));
        } else {
          isLegacyIndex = true;
        }
      } catch (e) {
        debugPrint('StorageService.importFullBackup: índice inválido: $e');
        isLegacyIndex = true;
      }
    }

    // Old Backup (only documents): To migrate every document to Notebook + Note.
    if (isLegacyIndex) {
      for (final id in legacyDocIds) {
        final doc = await load(id);
        if (doc == null) continue;
        restored.add(await _migrateDocumentToNotebook(base, doc));
      }
    }

    await _updateIndex(base, (metas) {
      for (final m in restored) {
        metas.removeWhere((e) => e.id == m.id);
        metas.add(m);
      }
    });
    return restored.length;
  }

  // ------------------------------------------------------------------------------------- Orphan
  // imaging clearance
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  /// Collect all the image routes referred to by an active Note.
  Future<Set<String>> _collectReferencedImagePaths() async {
    final base = await _baseDir();
    final referenced = <String>{};

    // 1. To conduct all the notebooks of the index and load their notes.
    final metas = await _readIndex(base);
    for (final meta in metas) {
      final nbFile = await _notebookFile(base, meta.id);
      if (!await nbFile.exists()) continue;
      try {
        final raw = await nbFile.readAsString();
        if (raw.trim().isEmpty) continue;
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final noteIds = (json['noteIds'] as List? ?? [])
            .map((e) => e as String)
            .toList();
        for (final nid in noteIds) {
          final note = await loadNote(nid);
          if (note == null) continue;
          _extractImagePaths(note, referenced);
        }
      } catch (e) {
        debugPrint('StorageService._collectReferencedImagePaths: $e');
      }
    }

    // 2. Also consider images in the bin (do not erase if they could be restored).
    final trashDir = Directory('${base.path}/trash');
    if (await trashDir.exists()) {
      await for (final entity in trashDir.list()) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        try {
          final raw = await entity.readAsString();
          if (raw.trim().isEmpty) continue;
          // Try as Note
          final noteJson = jsonDecode(raw);
          if (noteJson is Map<String, dynamic> && noteJson.containsKey('pages')) {
            final note = Note.fromJson(noteJson);
            _extractImagePaths(note, referenced);
          }
        } catch (e) {
          debugPrint('StorageService._collectReferencedImagePaths: $e');
        }
      }
    }

    // 3. Versiones locales (historial): restaurarlas no debe dejar huecos.
    final versionsDir = Directory('${base.path}/versions');
    if (await versionsDir.exists()) {
      await for (final entity in versionsDir.list(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.json.gz')) continue;
        try {
          final raw = utf8.decode(gzip.decode(await entity.readAsBytes()));
          final json = jsonDecode(raw);
          if (json is Map<String, dynamic>) {
            _extractImagePaths(Note.fromJson(json), referenced);
          }
        } catch (e) {
          debugPrint('StorageService._collectReferencedImagePaths: $e');
        }
      }
    }

    return referenced;
  }

  /// Extract all photo routes from a Note (images + templates custom).
  void _extractImagePaths(Note note, Set<String> referenced) {
    for (final page in note.pages) {
      for (final img in page.images) {
        referenced.add(img.localPath);
      }
      final tplPath = page.template.imagePath;
      if (tplPath != null) referenced.add(tplPath);
    }
    for (final r in note.recordings) {
      referenced.add(r.path);
    }
  }

  bool _collectingOrphans = false;

  /// Eliminates images from `inklus/images/` That are not referred to by any Note (an asset or a
  /// bin).
  ///
  /// The modified images do less than [minAge] they are respected: they may belong to a note whose
  /// autopreserve has been put up and put to them.
  Future<void> collectOrphanedImages({
    Duration minAge = const Duration(minutes: 10),
  }) async {
    if (_collectingOrphans) return;
    _collectingOrphans = true;
    try {
      final base = await _baseDir();
      final referenced = await _collectReferencedImagePaths();
      final now = DateTime.now();
      var deleted = 0;

      // Images and note audios (the audios are recorded at `audio/<nota>/`).
      for (final name in ['images', 'audio']) {
        final dir = Directory('${base.path}/$name');
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(recursive: true)) {
          if (entity is! File) continue;
          if (referenced.contains(entity.path)) continue;
          try {
            if (now.difference(await entity.lastModified()) < minAge) continue;
            await entity.delete();
            deleted++;
          } catch (e) {
            debugPrint('StorageService.collectOrphanedImages: ${entity.path}: $e');
          }
        }
      }

      if (deleted > 0) {
        debugPrint('StorageService: $deleted imagen(es) huérfana(s) eliminada(s).');
      }
    } catch (e) {
      debugPrint('StorageService.collectOrphanedImages: $e');
    } finally {
      _collectingOrphans = false;
    }
  }
}

/// Type of bin item.
enum TrashKind {
  /// Full notebook (with his notes).
  notebook,

  /// Note deleted from a notebook that remains.
  note,

  /// Old format document.
  legacyDocument,
}

/// Reaper Element, ready to be shown.
class TrashEntry {
  const TrashEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.deletedAt,
    this.colorValue,
    this.noteCount = 0,
    this.notebookId,
    this.notebookTitle,
  });

  final String id;
  final TrashKind kind;
  final String title;
  final DateTime deletedAt;
  final int? colorValue;

  /// Notes from the notebook ([TrashKind.notebook]).
  final int noteCount;

  /// A notebook from which a note came ([TrashKind.note]).
  final String? notebookId;
  final String? notebookTitle;

  /// That's his few few days before his automatic purge.
  int get daysLeft {
    final left = StorageService.trashRetention -
        DateTime.now().difference(deletedAt);
    return left.isNegative ? 0 : (left.inMinutes / Duration.minutesPerDay).ceil();
  }
}
