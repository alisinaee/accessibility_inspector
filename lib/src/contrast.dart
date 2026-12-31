import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Minimum WCAG 2.1 AA contrast ratio for normal text.
const double wcagAANormalContrast = 4.5;

/// Minimum WCAG 2.1 AA contrast ratio for large text.
const double wcagAALargeContrast = 3.0;

/// Minimum WCAG 2.1 AAA contrast ratio for normal text.
const double wcagAAANormalContrast = 7.0;

/// Minimum WCAG 2.1 AAA contrast ratio for large text.
const double wcagAAALargeContrast = 4.5;

/// Computes the WCAG 2.1 relative luminance of [color] in the range `0.0..1.0`.
double relativeLuminance(Color color) => color.computeLuminance();

/// Computes the WCAG 2.1 contrast ratio between [foreground] and [background].
///
/// If [foreground] is translucent, it is alpha-composited over [background]
/// before computing luminance. The returned ratio lies in the range `1.0..21.0`.
double contrastRatio(Color foreground, Color background) {
  final effectiveForeground = Color.alphaBlend(foreground, background);
  final l1 = relativeLuminance(effectiveForeground);
  final l2 = relativeLuminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Returns whether [foreground] on [background] satisfies WCAG 2.1 AA contrast.
///
/// Normal text requires at least `4.5:1`. When [largeText] is `true`, the
/// threshold is relaxed to `3.0:1`.
bool meetsWcagAA(
  Color foreground,
  Color background, {
  bool largeText = false,
}) {
  final threshold = largeText ? wcagAALargeContrast : wcagAANormalContrast;
  return contrastRatio(foreground, background) >= threshold;
}

/// Returns whether [foreground] on [background] satisfies WCAG 2.1 AAA contrast.
///
/// Normal text requires at least `7.0:1`. When [largeText] is `true`, the
/// threshold is relaxed to `4.5:1`.
bool meetsWcagAAA(
  Color foreground,
  Color background, {
  bool largeText = false,
}) {
  final threshold = largeText ? wcagAAALargeContrast : wcagAAANormalContrast;
  return contrastRatio(foreground, background) >= threshold;
}

/// Returns whether a text style qualifies as large text under WCAG 2.1.
///
/// WCAG defines large text as at least 18pt (~24 logical px) normal weight,
/// or at least 14pt (~18.67 logical px) bold (`FontWeight.w700` or heavier).
bool isLargeWcagText({double? fontSize, FontWeight? fontWeight}) {
  if (fontSize == null) {
    return false;
  }
  if (fontSize >= 24.0) {
    return true;
  }
  final weightValue = fontWeight?.value ?? FontWeight.normal.value;
  return fontSize >= 18.67 && weightValue >= FontWeight.w700.value;
}

/// Returns `true` if [color] is completely opaque without using deprecated
/// channel getters.
bool isOpaqueColor(Color color) {
  return Color.alphaBlend(color, const Color(0xFF000000)) ==
      Color.alphaBlend(color, const Color(0xFFFFFFFF));
}

/// Returns `true` if [color] is completely transparent without using deprecated
/// channel getters.
bool isFullyTransparentColor(Color color) {
  return Color.alphaBlend(color, const Color(0xFF000000)) ==
          const Color(0xFF000000) &&
      Color.alphaBlend(color, const Color(0xFFFFFFFF)) ==
          const Color(0xFFFFFFFF);
}
