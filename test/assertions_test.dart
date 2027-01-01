// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pure assertion helpers', () {
    test('checkMinTapTarget returns null for compliant size', () {
      expect(checkMinTapTarget(const Size(48, 48)), isNull);
      expect(checkMinTapTarget(const Size(64, 52)), isNull);
    });

    test('checkMinTapTarget flags undersized width or height', () {
      final widthIssue = checkMinTapTarget(
        const Size(36, 48),
        widgetType: 'GestureDetector',
        description: 'close icon',
      );
      expect(widthIssue, isNotNull);
      expect(widthIssue!.rule, A11yRule.tapTargetSize);
      expect(widthIssue.severity, A11ySeverity.error);
      expect(widthIssue.message, contains('close icon'));

      final heightIssue = checkMinTapTarget(const Size(48, 30));
      expect(heightIssue, isNotNull);
      expect(heightIssue!.rule, A11yRule.tapTargetSize);
    });

    test('checkContrast respects normal and large text thresholds', () {
      expect(checkContrast(Colors.black, Colors.white), isNull);

      final failingNormal = checkContrast(
        const Color(0xFF949494),
        Colors.white,
        description: 'Caption',
      );
      expect(failingNormal, isNotNull);
      expect(failingNormal!.rule, A11yRule.contrastRatio);
      expect(failingNormal.message, contains('Caption'));

      final passingLarge = checkContrast(
        const Color(0xFF949494),
        Colors.white,
        largeText: true,
      );
      expect(passingLarge, isNull);
    });

    test('checkHasSemanticsLabel validates non-empty labels', () {
      expect(checkHasSemanticsLabel('Submit'), isNull);

      final nullIssue = checkHasSemanticsLabel(null, widgetType: 'IconButton');
      expect(nullIssue, isNotNull);
      expect(nullIssue!.rule, A11yRule.missingSemanticsLabel);

      final blankIssue = checkHasSemanticsLabel('   ');
      expect(blankIssue, isNotNull);
    });

    test('expectCleanA11yReport passes when empty', () {
      expect(
        () => expectCleanA11yReport(A11yAuditReport.empty),
        returnsNormally,
      );
    });

    test('expectCleanA11yReport throws on errors', () {
      final report = A11yAuditReport(
        issues: const [
          A11yIssue(
            rule: A11yRule.tapTargetSize,
            severity: A11ySeverity.error,
            message: 'Too small',
            bounds: Rect.fromLTWH(0, 0, 24, 24),
            widgetType: 'GestureDetector',
            suggestedFix: 'Resize to 48x48',
          ),
        ],
      );

      expect(
        () => expectCleanA11yReport(report),
        throwsA(isA<A11yAuditFailure>()),
      );
      expect(
        () => expectCleanA11yReport(report, allowWarnings: true),
        throwsA(isA<A11yAuditFailure>()),
      );
    });

    test('expectCleanA11yReport respects allowWarnings flag', () {
      final warningOnly = A11yAuditReport(
        issues: const [
          A11yIssue(
            rule: A11yRule.textScaleOverflow,
            severity: A11ySeverity.warning,
            message: 'Truncated',
            bounds: Rect.fromLTWH(0, 0, 100, 20),
            widgetType: 'Text',
            suggestedFix: 'Allow wrapping',
          ),
        ],
      );

      expect(warningOnly.passed, isTrue);
      expect(
        () => expectCleanA11yReport(warningOnly),
        throwsA(isA<A11yAuditFailure>()),
      );
      expect(
        () => expectCleanA11yReport(warningOnly, allowWarnings: true),
        returnsNormally,
      );
    });
  });
}
