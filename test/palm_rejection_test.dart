// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/palm_rejection.dart';

void main() {
  late DateTime now;
  late PalmRejection palm;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    palm = PalmRejection(clock: () => now);
  });

  test('Accept a normal finger touch when the stylus is idle', () {
    expect(palm.rejectTouch(), isFalse);
  });

  test('Reject touches while the stylus is down', () {
    palm.stylusDownEvent(1);
    expect(palm.rejectTouch(), isTrue);
  });

  test('Reject touches just after stylus lift', () {
    palm.stylusDownEvent(1);
    palm.stylusUpEvent(1);
    now = now.add(const Duration(milliseconds: 200));
    expect(palm.rejectTouch(), isTrue);
    now = now.add(const Duration(milliseconds: 400));
    expect(palm.rejectTouch(), isFalse);
  });

  test('Reject palm contact when the hovering stylus approaches', () {
    palm.stylusHoverEvent();
    expect(palm.rejectTouch(), isTrue);
    now = now.add(const Duration(milliseconds: 500));
    expect(palm.rejectTouch(), isFalse);
  });

  test('Allow finger input during hover when hover blocking is disabled', () {
    palm.stylusHoverEvent();
    expect(palm.rejectTouch(hoverBlocks: false), isFalse);
    expect(palm.rejectTouch(), isTrue);
  });

  test('Continue rejecting touch during and immediately after stylus contact', () {
    palm.stylusDownEvent(1);
    expect(palm.rejectTouch(hoverBlocks: false), isTrue);
    palm.stylusUpEvent(1);
    now = now.add(const Duration(milliseconds: 200));
    expect(palm.rejectTouch(hoverBlocks: false), isTrue);
    now = now.add(const Duration(milliseconds: 300));
    palm.stylusHoverEvent();
    expect(palm.rejectTouch(hoverBlocks: false), isFalse);
    expect(palm.rejectTouch(hoverBlocks: false, radiusMajor: 40), isTrue);
  });

  test('Classify a large contact as a palm', () {
    expect(palm.rejectTouch(radiusMajor: 40), isTrue);
    expect(palm.rejectTouch(radiusMajor: 8), isFalse);
  });

  test('Recognize stylus device kinds', () {
    expect(PalmRejection.isStylusKind(PointerDeviceKind.stylus), isTrue);
    expect(PalmRejection.isStylusKind(PointerDeviceKind.invertedStylus), isTrue);
    expect(PalmRejection.isStylusKind(PointerDeviceKind.touch), isFalse);
  });
}
