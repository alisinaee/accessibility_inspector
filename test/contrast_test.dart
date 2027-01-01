// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WCAG 2.1 contrast helpers', () {
    test('relativeLuminance handles pure black and white', () {
      expect(relativeLuminance(Colors.black), closeTo(0.0, 1e-6));
      expect(relativeLuminance(Colors.white), closeTo(1.0, 1e-6));
    });

    test('contrastRatio returns 21:1 for black on white and is symmetric', () {
      final bw = contrastRatio(Colors.black, Colors.white);
      final wb = contrastRatio(Colors.white, Colors.black);
      expect(bw, closeTo(21.0, 0.01));
      expect(wb, closeTo(21.0, 0.01));
    });

    test('contrastRatio returns 1:1 for identical colors', () {
      expect(
        contrastRatio(const Color(0xFF336699), const Color(0xFF336699)),
        closeTo(1.0, 1e-6),
      );
    });

    test('contrastRatio matches known WCAG reference (#767676 on white)', () {
      final ratio = contrastRatio(const Color(0xFF767676), Colors.white);
      expect(ratio, closeTo(4.54, 0.05));
    });

    test('contrastRatio alpha-composites translucent foreground', () {
      final translucentBlack = Colors.black.withAlpha(128);
      final ratio = contrastRatio(translucentBlack, Colors.white);
      expect(ratio, lessThan(21.0));
      expect(ratio, greaterThan(3.0));
    });

    test('meetsWcagAA normal vs large text thresholds', () {
      // #767676 on white ~4.54:1 -> passes AA normal and large
      expect(meetsWcagAA(const Color(0xFF767676), Colors.white), isTrue);
      // #949494 on white ~3.03:1 -> fails AA normal, passes AA large
      expect(meetsWcagAA(const Color(0xFF949494), Colors.white), isFalse);
      expect(
        meetsWcagAA(const Color(0xFF949494), Colors.white, largeText: true),
        isTrue,
      );
    });

    test('meetsWcagAAA normal vs large text thresholds', () {
      // #595959 on white ~7.0:1 -> passes AAA normal
      expect(meetsWcagAAA(const Color(0xFF595959), Colors.white), isTrue);
      // #767676 on white ~4.54:1 -> fails AAA normal, passes AAA large
      expect(meetsWcagAAA(const Color(0xFF767676), Colors.white), isFalse);
      expect(
        meetsWcagAAA(const Color(0xFF767676), Colors.white, largeText: true),
        isTrue,
      );
    });

    test('isLargeWcagText evaluates size and weight correctly', () {
      expect(isLargeWcagText(fontSize: 16), isFalse);
      expect(isLargeWcagText(fontSize: 24), isTrue);
      expect(
        isLargeWcagText(fontSize: 19, fontWeight: FontWeight.w400),
        isFalse,
      );
      expect(
        isLargeWcagText(fontSize: 19, fontWeight: FontWeight.w700),
        isTrue,
      );
    });

    test('color opacity helpers avoid deprecated getters', () {
      expect(isOpaqueColor(Colors.black), isTrue);
      expect(isOpaqueColor(Colors.transparent), isFalse);
      expect(isOpaqueColor(const Color(0x80000000)), isFalse);

      expect(isFullyTransparentColor(Colors.transparent), isTrue);
      expect(isFullyTransparentColor(const Color(0x00123456)), isTrue);
      expect(isFullyTransparentColor(const Color(0x01123456)), isFalse);
      expect(isFullyTransparentColor(Colors.black), isFalse);
    });
  });
}
