// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Àsaving mode) for tablets and modest mobile: smaller images in memory and reduced cache. It's
/// remembered between sessions and takes effect at opening the following note.
abstract final class LowPowerMode {
  static const _pref = 'low_power_mode';
  static final ValueNotifier<bool> enabled = ValueNotifier(false);

  /// The main side (px) with which the images of the canvas are decoded.
  static int get canvasImageMaxSide => enabled.value ? 1280 : 2560;

  /// The budget for the cache of decoded images.
  static int get imageCacheBytes => (enabled.value ? 64 : 192) * 1024 * 1024;

  static Future<void> load() async {
    try {
      enabled.value = (await SharedPreferences.getInstance()).getBool(_pref) ?? false;
    } catch (_) {}
  }

  static Future<void> set(bool value) async {
    enabled.value = value;
    try {
      await (await SharedPreferences.getInstance()).setBool(_pref, value);
    } catch (_) {}
  }
}
