// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/stroke.dart';

/// One written symbol the user has said the meaning of.
class InkSample {
  /// What it is: one character.
  final String label;

  /// Its shape: [InkMemory.points] points along its strokes, centred, with its larger side 1.
  final List<double> shape;

  /// How far its foot lies below the feet of its neighbours and its head above their heads, in
  /// symbol heights. A y hangs below the line a 9 stands on.
  final double low, high;
  const InkSample(this.label, this.shape, this.low, this.high);

  Map<String, dynamic> toJson() => {
    'l': label,
    's': [for (final v in shape) (v * 1000).round() / 1000],
    'lo': (low * 100).round() / 100,
    'hi': (high * 100).round() / 100,
  };

  static InkSample? fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final label = j['l'], shape = j['s'];
    if (label is! String || label.length != 1 || shape is! List) return null;
    if (shape.length != InkMemory.points * 2 || shape.any((v) => v is! num || !v.isFinite)) {
      return null;
    }
    double number(String key) {
      final v = j[key];
      return v is num && v.isFinite ? v.toDouble().clamp(-5.0, 5.0) : 0;
    }

    return InkSample(label, [for (final v in shape) (v as num).toDouble()], number('lo'), number('hi'));
  }
}

/// What a symbol was recognised as from the user's own samples.
class InkMatch {
  final String label;

  /// How far the nearest sample of [label] is: 0 is the same shape.
  final double distance;

  /// How much further the nearest sample of any other symbol is.
  final double margin;
  const InkMatch(this.label, this.distance, this.margin);

  /// Near enough to a sample, and clearly nearer than to anything else.
  bool get sure => distance <= InkMemory.near && margin >= InkMemory.apart;
}

/// The user's own handwriting, as far as the app has been told what it says.
///
/// A handwriting recogniser knows how people write in general. It does not know that this
/// person's y has a short tail and looks like a 9, or that their 4 is open at the top. Every time
/// a reading of a formula is confirmed, each symbol in it is kept here with what it turned out to
/// be: the ones that were read right, and above all the ones the user had to correct. The next
/// time, a symbol that looks like one of these samples is read as that sample was.
///
/// Nothing leaves the device: the samples are a few numbers per symbol in the app's settings.
class InkMemory {
  InkMemory([List<InkSample>? samples]) : _samples = samples ?? [];

  /// Points a shape is reduced to.
  static const points = 24;

  /// A shape this close to a sample is taken for the same symbol, if nothing else is as close.
  static const near = 0.27;
  static const apart = 0.07;

  /// Samples kept of one symbol, and in all: the newest stay.
  static const perLabel = 14;
  static const most = 700;

  final List<InkSample> _samples;
  List<InkSample> get samples => List.unmodifiable(_samples);
  bool get isEmpty => _samples.isEmpty;

  /// The symbol written with [strokes] as a shape that can be compared, or null for a mark too
  /// small to have one (a dot).
  static List<double>? shapeOf(List<Stroke> strokes) {
    final all = <Offset>[];
    final lengths = <double>[];
    var total = 0.0;
    for (final s in strokes) {
      var length = 0.0;
      for (var k = 1; k < s.points.length; k++) {
        length += (s.points[k].offset - s.points[k - 1].offset).distance;
      }
      lengths.add(length);
      total += length;
    }
    if (total < 1e-6) return null;
    // Every stroke gets its share of the points by its length, at least two.
    final strokeCount = strokes.where((s) => s.points.isNotEmpty).length;
    if (strokeCount * 2 > points) return null;
    var left = points;
    for (var n = 0; n < strokes.length; n++) {
      final s = strokes[n];
      if (s.points.isEmpty) continue;
      final remaining = strokes.skip(n + 1).where((o) => o.points.isNotEmpty).length;
      final share = remaining == 0
          ? left
          : (points * lengths[n] / total).round().clamp(2, left - remaining * 2);
      left -= share;
      // [share] points evenly along the stroke.
      final step = lengths[n] / (share - 1);
      var walked = 0.0, next = 0.0;
      var placed = 0;
      for (var k = 1; k < s.points.length && placed < share; k++) {
        final a = s.points[k - 1].offset, b = s.points[k].offset;
        final d = (b - a).distance;
        while (placed < share && next <= walked + d + 1e-9) {
          final t = d < 1e-9 ? 0.0 : ((next - walked) / d).clamp(0.0, 1.0);
          all.add(Offset.lerp(a, b, t)!);
          placed++;
          next += step;
          if (step < 1e-9) break;
        }
        walked += d;
      }
      while (placed < share) {
        all.add(s.points.last.offset);
        placed++;
      }
    }
    if (all.length != points) return null;
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final p in all) {
      l = math.min(l, p.dx);
      t = math.min(t, p.dy);
      r = math.max(r, p.dx);
      b = math.max(b, p.dy);
    }
    final size = math.max(r - l, b - t);
    if (size < 1e-6) return null;
    final cx = (l + r) / 2, cy = (t + b) / 2;
    return [
      for (final p in all) ...[(p.dx - cx) / size, (p.dy - cy) / size],
    ];
  }

  static double _distance(List<double> a, List<double> b) {
    var total = 0.0;
    for (var k = 0; k < points; k++) {
      final dx = a[2 * k] - b[2 * k], dy = a[2 * k + 1] - b[2 * k + 1];
      total += math.sqrt(dx * dx + dy * dy);
    }
    return total / points;
  }

  /// What the symbol written with [strokes] is, by the samples. Null when there are none, or it
  /// has no shape.
  InkMatch? match(List<Stroke> strokes, {double low = 0, double high = 0}) {
    final shape = shapeOf(strokes);
    if (shape == null || _samples.isEmpty) return null;
    final nearest = <String, double>{};
    for (final s in _samples) {
      // Where it stands on the line counts too: that is what tells a y from a 9.
      final d = _distance(shape, s.shape) + 0.05 * ((s.low - low).abs() + (s.high - high).abs());
      final known = nearest[s.label];
      if (known == null || d < known) nearest[s.label] = d;
    }
    final order = nearest.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final other = order.length > 1 ? order[1].value : double.infinity;
    return InkMatch(order.first.key, order.first.value, other - order.first.value);
  }

  /// Keeps the symbol written with [strokes] as a sample of [label].
  void learn(String label, List<Stroke> strokes, {double low = 0, double high = 0}) {
    if (label.length != 1 || label.trim().isEmpty) return;
    final shape = shapeOf(strokes);
    if (shape == null) return;
    _samples.add(InkSample(label, shape, low.clamp(-5.0, 5.0), high.clamp(-5.0, 5.0)));
    // The newest samples of a symbol stay: handwriting changes, and so do mistakes.
    final same = [
      for (var k = 0; k < _samples.length; k++)
        if (_samples[k].label == label) k,
    ];
    if (same.length > perLabel) _samples.removeAt(same.first);
    if (_samples.length > most) _samples.removeAt(0);
  }

  void clear() => _samples.clear();

  String toJson() => jsonEncode([for (final s in _samples) s.toJson()]);

  factory InkMemory.fromJson(String? text) {
    if (text == null || text.isEmpty) return InkMemory();
    try {
      final list = jsonDecode(text);
      if (list is! List) return InkMemory();
      final samples = [for (final j in list.take(most)) ?InkSample.fromJson(j)];
      return InkMemory(samples);
    } on FormatException {
      return InkMemory();
    }
  }

  // ---------------------------------------------------------------- kept on the device

  static const _key = 'ink_memory_v1';
  static InkMemory? _loaded;

  /// The memory kept in the app's settings, read once.
  static Future<InkMemory> load() async {
    final known = _loaded;
    if (known != null) return known;
    try {
      final prefs = await SharedPreferences.getInstance();
      return _loaded = InkMemory.fromJson(prefs.getString(_key));
    } catch (_) {
      return _loaded = InkMemory();
    }
  }

  /// Writes the memory back after it has learned something.
  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, toJson());
    } catch (_) {
      // Not kept this time; it is learned again at the next correction.
    }
  }

  /// Forgets what was read from settings; for tests.
  static void forget() => _loaded = null;
}
