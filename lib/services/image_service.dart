// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../models/id.dart';
import '../models/page.dart';
import 'app_paths.dart';
import 'low_power_mode.dart';

/// A photo of 12 MP with full size takes about 48 MB in memory and 2560 px ~ 20 MB (and most of
/// them are quite less). The screen does not have a place to figure out how to get a part of the
/// sheet and the sheet rarely goes beyond that width at pixels.
const int kCanvasImageMaxSide = 2560;

/// Solves images that a page needs when exporting them.
typedef ExportImageResolver = Future<Map<String, ui.Image>> Function(Page page);

/// Unit Image Management: - copies the select files to the app's data folder (so that
///   The document remains valid even if the original file is moved)
/// - Decodifies `ui.Image` so that they can be pitted and measured.
class ImageService {
  /// Copy an elected file to `inklus/images/` and back the new route.
  Future<String> importToApp(String sourcePath) async {
    final folder = await AppPaths.images();
    final ext = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'img';
    final dest = '${folder.path}/${newId('img')}.$ext';
    await File(sourcePath).copy(dest);
    return dest;
  }

  /// Read and decode a local image. If its bigger side goes beyond [maxSide] and decodification as
  /// low as possible (while maintaining the ratio). `null` = original size.
  Future<ui.Image> decode(String path, {int? maxSide = kCanvasImageMaxSide}) async {
    // The default value of the canvas is adapted to the saving mode).
    if (maxSide == kCanvasImageMaxSide) maxSide = LowPowerMode.canvasImageMaxSide;
    final bytes = await File(path).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final size = fitWithin(descriptor.width, descriptor.height, maxSide);
    final codec = await descriptor.instantiateCodec(
      targetWidth: size?.$1,
      targetHeight: size?.$2,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    }
  }

  /// Reduction size for that bigger side of [width]×[height] Do not pass [maxSide]or null if it
  /// already fits (or there's no limit).
  @visibleForTesting
  static (int, int)? fitWithin(int width, int height, int? maxSide) {
    final longest = width > height ? width : height;
    if (maxSide == null || longest <= maxSide) return null;
    final f = maxSide / longest;
    return ((width * f).round().clamp(1, maxSide), (height * f).round().clamp(1, maxSide));
  }

  /// Images (photos and template) of [pages] to export to [maxDimension] px. Until the resolution
  /// of the canvas the cache is re-used and above them are decoded to export resolution so that
  /// they do not lose their sharpness. The returned map retains their images even though cache
  /// evicted them while export.
  Future<Map<String, ui.Image>> imagesForExport(
    Iterable<Page> pages, {
    int maxDimension = kCanvasImageMaxSide,
  }) async {
    final paths = <String>{
      for (final page in pages) ...[
        for (final item in page.images) item.localPath,
        if (page.template.imagePath != null) page.template.imagePath!,
      ],
    };
    final result = <String, ui.Image>{};
    for (final path in paths) {
      if (maxDimension <= kCanvasImageMaxSide) {
        await ensureCached(path);
        final img = cache[path];
        if (img != null) result[path] = img;
      } else {
        try {
          result[path] = await decode(path, maxSide: maxDimension);
        } catch (e) {
          debugPrint('ImageService.imagesForExport: $e');
        }
      }
    }
    return result;
  }

  /// A collection of decoded images (key = local path), accompanied by memory with an LRU eviction.
  /// The canvas is consulted to paint and asynchronous and asynchronous form.
  final BoundedImageCache cache = BoundedImageCache();

  /// Decoding routes (prevents decoding the same image twice as several calls come before the
  /// first).
  final Map<String, Future<void>> _pending = {};

  /// Assure that the image of [path] It's decoded and cache.
  Future<void> ensureCached(String path) {
    if (cache.containsKey(path)) return Future.value();
    return _pending.putIfAbsent(path, () async {
      try {
        cache[path] = await decode(path);
      } catch (e) {
        debugPrint('ImageService.ensureCached: $e');
      } finally {
        unawaited(_pending.remove(path));
      }
    });
  }
}

/// Mapping images with memory budget (RGBA pixel bytes).
///
/// Overcome [maxBytes] The least used images have been evicted recently. `dispose()`an explicitly
/// (they may be in use by an currently undergoing frame or export) and are released by the GC.
class BoundedImageCache extends MapBase<String, ui.Image> {
  BoundedImageCache({int? maxBytes}) : maxBytes = maxBytes ?? LowPowerMode.imageCacheBytes;

  final int maxBytes;
  // ignore: prefer_collection_literals
  final LinkedHashMap<String, ui.Image> _map = LinkedHashMap();
  int _bytes = 0;

  int get currentBytes => _bytes;

  /// It increases with each added image: the painters compare them to figure out if they should
  /// repaint (the instance of the Map is always the same).
  int get version => _version;
  int _version = 0;

  static int _sizeOf(ui.Image img) => img.width * img.height * 4;

  @override
  ui.Image? operator [](Object? key) {
    final img = _map.remove(key);
    if (img == null) return null;
    _map[key as String] = img; // marca como usada recientemente
    return img;
  }

  @override
  void operator []=(String key, ui.Image value) {
    final old = _map.remove(key);
    if (old != null) _bytes -= _sizeOf(old);
    _map[key] = value;
    _bytes += _sizeOf(value);
    _version++;
    // Uncover old ones but never put them back into them.
    while (_bytes > maxBytes && _map.length > 1) {
      final oldestKey = _map.keys.first;
      final evicted = _map.remove(oldestKey)!;
      _bytes -= _sizeOf(evicted);
    }
  }

  @override
  void clear() {
    _map.clear();
    _bytes = 0;
  }

  @override
  Iterable<String> get keys => _map.keys;

  @override
  ui.Image? remove(Object? key) {
    final img = _map.remove(key);
    if (img != null) _bytes -= _sizeOf(img);
    return img;
  }

  @override
  bool containsKey(Object? key) => _map.containsKey(key);
}
