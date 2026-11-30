// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

/// Retirement and maintenance services share E / S benefits.

int _tmpCounter = 0;

/// Random assumption of the temporates: [writeJsonAtomic] write from new isolates, where
/// [_tmpCounter] Restart at 0.
final Random _tmpRandom = Random();

/// Write [data] (String or `List<int>`) [file] and how to ** * atomic **: first at a time by the
/// destination and then `rename`If the app's closed at half write, the original file remains intact
/// (never truncated).
Future<void> writeAtomic(File file, Object data) async {
  await file.parent.create(recursive: true);
  final tmp = File(
    '${file.path}.tmp-${DateTime.now().microsecondsSinceEpoch}-'
    '${_tmpCounter++}-${_tmpRandom.nextInt(1 << 32)}',
  );
  try {
    if (data is String) {
      await tmp.writeAsString(data, flush: true);
    } else if (data is List<int>) {
      await tmp.writeAsBytes(data, flush: true);
    } else {
      throw ArgumentError('writeAtomic: unsupported type ${data.runtimeType}');
    }
    await tmp.rename(file.path);
  } catch (e) {
    // Do not leave temporary orphans.
    try {
      if (await tmp.exists()) await tmp.delete();
    } catch (_) {}
    rethrow;
  }
}

/// Une [base] with a relative route [relative] from an outside file (e.g. an entry of ZIP) **
/// rejecting ** absolute or escape routes from [base] with `..` (protection from * zip-slip *).
///
/// Returns null if the route isn't secure.
String? safeJoin(String base, String relative) {
  if (relative.isEmpty ||
      relative.startsWith('/') ||
      relative.startsWith('\\') ||
      relative.contains('\\') ||
      RegExp(r'^[a-zA-Z]:').hasMatch(relative)) {
    return null;
  }
  final parts = relative.split('/');
  for (final p in parts) {
    if (p == '..' || p == '.') return null;
  }
  if (parts.last.isEmpty) return null;
  return '$base/$relative';
}

/// Simple (without directories) file name secure to write into a folder itself. Returns null for
/// ','. '.,'.. '.
String? safeFileName(String path) {
  final name = path.split('/').last.split('\\').last;
  if (name.isEmpty || name == '.' || name == '..') return null;
  return name;
}

/// The first step from which JSON decodifies itself into another isolate to avoid blocking the IU
/// (large notes with thousands of strokes).
const int kIsolateJsonThreshold = 128 * 1024;

/// Pig points from which a note is saved at another isolate (~ 20k JSON's points pounding 600 KB:
/// under, throwing the isolate costs more than saving).
const int kBackgroundSavePoints = 20000;

/// Decodifies JSON and if great, does so at a separate isolate. The result goes back with
/// `Isolate.exit` (transfer without a profound copy).
Future<Object?> decodeJsonAsync(String raw) async {
  if (raw.length < kIsolateJsonThreshold) return jsonDecode(raw);
  return Isolate.run(() => jsonDecode(raw));
}

/// Serializes [json] (maps / lists already built, for example) `note.toJson()`) and writes with
/// [writeAtomic]with. [background] The coding and writing occur at another isolate: the IUI thread
/// only pays for the copies of the map, but does not `jsonEncode` (expensive with hundreds of
/// pieces).
Future<void> writeJsonAtomic(
  File file,
  Object json, {
  bool background = false,
}) {
  if (!background) return writeAtomic(file, jsonEncode(json));
  final path = file.path;
  return Isolate.run(() => writeAtomic(File(path), jsonEncode(json)));
}

/// It runs asynchronous tasks from one to one (simple mutex based on Futations). It prevents two
/// leapes--modition--writing from the same file from stepping on.
class SerialQueue {
  Future<void> _tail = Future.value();

  Future<T> run<T>(Future<T> Function() task) {
    final result = _tail.then((_) => task());
    // The tail goes on though the task goes wrong.
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }
}
