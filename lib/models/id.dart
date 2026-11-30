// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

final Random _random = Random();
int _counter = 0;

/// It generates a unique identifier with legible prefix.
///
/// It combines a clock (µs), a monotonous counter and a random sufix: two ids created in the same
/// microsegund (e. g.) never match.
String newId(String prefix) {
  _counter = (_counter + 1) & 0xFFFFF;
  final rand = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_counter.toRadixString(36)}$rand';
}
