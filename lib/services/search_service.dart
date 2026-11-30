// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/note.dart';
import 'file_utils.dart';
import 'storage_service.dart';

/// Where's the text that's been matching from.
enum SearchSource { title, typed, handwriting }

/// A coincidence inside a note.
class SearchMatch {
  const SearchMatch({
    required this.pageIndex,
    required this.pageId,
    required this.snippet,
    required this.source,
  });

  /// Page (0-based) or -1 if the title coincided.
  final int pageIndex;
  final String? pageId;
  final String snippet;
  final SearchSource source;
}

/// Result: a note with his coincidences.
class SearchResult {
  const SearchResult({
    required this.noteId,
    required this.notebookId,
    required this.noteTitle,
    required this.matches,
  });

  final String noteId;
  final String notebookId;
  final String noteTitle;
  final List<SearchMatch> matches;
}

/// Content search index (offline, local).
///
/// For each note, his title remains and, by page, his ** text ** (text boxes, recalculates as an
/// indexer) and his ** recognized writing ** (OCR / ML Kit, remains unchanged until his and his
/// and his new page are recognised).
///
/// The search ignores capital and accents ("mathematicians" finds "Mathematics"). Archive:
/// `<appSupport>/inklus/search_index.json`.
class SearchService {
  SearchService({StorageService? storage}) : _storage = storage ?? StorageService.instance;

  /// A shared instance (library and editor) sees the same index.
  static final SearchService instance = SearchService();

  static const _fileName = 'search_index.json';
  static const _version = 2;

  final StorageService _storage;
  final Map<String, _NoteIndex> _index = {};
  bool _loaded = false;

  Future<File> _file() async {
    final base = await _storage.baseDirectory();
    return File('${base.path}/$_fileName');
  }

  /// Loan the index (once). Old version indices are discarded and rebuilt at the opening of the
  /// notes.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final json = jsonDecode(await f.readAsString());
      if (json is! Map<String, dynamic> || json['v'] != _version) return;
      for (final e in (json['notes'] as Map<String, dynamic>).entries) {
        _index[e.key] = _NoteIndex.fromJson(e.value as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('SearchService.load: $e');
    }
  }

  Future<void> _save() async {
    try {
      await writeAtomic(
        await _file(),
        jsonEncode({
          'v': _version,
          'notes': {for (final e in _index.entries) e.key: e.value.toJson()},
        }),
      );
    } catch (e) {
      debugPrint('SearchService._save: $e');
    }
  }

  /// (re) indicates a note. The text typed is taken from the note and previously recognised writing
  /// is preserved by page.
  Future<void> indexNote(String notebookId, Note note) async {
    await load();
    final previous = _index[note.id];
    _index[note.id] = _NoteIndex(
      noteId: note.id,
      notebookId: notebookId,
      title: note.title,
      pages: [
        for (final page in note.pages)
          _PageIndex(
            pageId: page.id,
            typed: page.textItems.map((t) => t.text).where((t) => t.isNotEmpty).join('\n'),
            handwriting: previous?.pages
                    .where((p) => p.pageId == page.id)
                    .map((p) => p.handwriting)
                    .firstOrNull ??
                '',
          ),
      ],
    );
    await _save();
  }

  /// Save the recognized text from a page's write.
  Future<void> setHandwriting(String noteId, String pageId, String text) async {
    await load();
    final note = _index[noteId];
    if (note == null) return;
    final i = note.pages.indexWhere((p) => p.pageId == pageId);
    if (i < 0) return;
    note.pages[i] = note.pages[i].copyWith(handwriting: text);
    await _save();
  }

  Future<void> removeNote(String noteId) async {
    await load();
    if (_index.remove(noteId) != null) await _save();
  }

  /// Search all indexed notes (or only at [onlyNoteId]).
  List<SearchResult> search(String query, {String? onlyNoteId}) {
    final q = normalize(query.trim());
    if (q.isEmpty) return [];
    final results = <SearchResult>[];
    for (final note in _index.values) {
      if (onlyNoteId != null && note.noteId != onlyNoteId) continue;
      final matches = <SearchMatch>[];
      if (normalize(note.title).contains(q)) {
        matches.add(SearchMatch(
          pageIndex: -1,
          pageId: null,
          snippet: note.title,
          source: SearchSource.title,
        ));
      }
      for (var i = 0; i < note.pages.length; i++) {
        final page = note.pages[i];
        for (final (text, source) in [
          (page.typed, SearchSource.typed),
          (page.handwriting, SearchSource.handwriting),
        ]) {
          final snippet = _snippet(text, q);
          if (snippet != null) {
            matches.add(SearchMatch(
              pageIndex: i,
              pageId: page.pageId,
              snippet: snippet,
              source: source,
            ));
          }
        }
      }
      if (matches.isNotEmpty) {
        results.add(SearchResult(
          noteId: note.noteId,
          notebookId: note.notebookId,
          noteTitle: note.title,
          matches: matches,
        ));
      }
    }
    return results;
  }

  /// Minipes and with no accents to compare.
  static String normalize(String s) {
    const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
    const to = 'aaaaaeeeeiiiiooooouuuunc';
    final lower = s.toLowerCase();
    final buf = StringBuffer();
    for (final ch in lower.split('')) {
      final i = from.indexOf(ch);
      buf.write(i >= 0 ? to[i] : ch);
    }
    return buf.toString();
  }

  /// Fragment of ~ 70 characters around coincidence, or null. (Normalization does not change
  /// length, so the indexes are valid.)
  static String? _snippet(String text, String normalizedQuery) {
    if (text.isEmpty) return null;
    final idx = normalize(text).indexOf(normalizedQuery);
    if (idx < 0) return null;
    final start = (idx - 30).clamp(0, text.length);
    final end = (idx + normalizedQuery.length + 30).clamp(0, text.length);
    return '${start > 0 ? '…' : ''}${text.substring(start, end).replaceAll('\n', ' ')}'
        '${end < text.length ? '…' : ''}';
  }

  int get indexedNotes => _index.length;
}

class _NoteIndex {
  _NoteIndex({
    required this.noteId,
    required this.notebookId,
    required this.title,
    required this.pages,
  });

  final String noteId;
  final String notebookId;
  final String title;
  final List<_PageIndex> pages;

  factory _NoteIndex.fromJson(Map<String, dynamic> j) => _NoteIndex(
        noteId: j['id'] as String,
        notebookId: j['nb'] as String? ?? '',
        title: j['title'] as String? ?? '',
        pages: (j['pages'] as List? ?? [])
            .map((p) => _PageIndex.fromJson(p as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': noteId,
        'nb': notebookId,
        'title': title,
        'pages': [for (final p in pages) p.toJson()],
      };
}

class _PageIndex {
  const _PageIndex({required this.pageId, required this.typed, required this.handwriting});

  final String pageId;
  final String typed;
  final String handwriting;

  _PageIndex copyWith({String? handwriting}) =>
      _PageIndex(pageId: pageId, typed: typed, handwriting: handwriting ?? this.handwriting);

  factory _PageIndex.fromJson(Map<String, dynamic> j) => _PageIndex(
        pageId: j['id'] as String? ?? '',
        typed: j['typed'] as String? ?? '',
        handwriting: j['ink'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': pageId,
        if (typed.isNotEmpty) 'typed': typed,
        if (handwriting.isNotEmpty) 'ink': handwriting,
      };
}
