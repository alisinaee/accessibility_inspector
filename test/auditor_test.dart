// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const auditor = A11yAuditor();

  Future<A11yAuditReport> auditWidget(
    WidgetTester tester,
    Widget child, {
    double minTapTarget = 48.0,
    double minContrastRatio = 4.5,
    double textScale = 1.0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byType(Scaffold));
    return auditor.audit(
      context,
      minTapTarget: minTapTarget,
      minContrastRatio: minContrastRatio,
    );
  }

  group('Tap target size detection', () {
    testWidgets('flags undersized GestureDetector', (tester) async {
      final report = await auditWidget(
        tester,
        GestureDetector(
          onTap: () {},
          child: const SizedBox(
            width: 30,
            height: 30,
            child: Icon(Icons.close, semanticLabel: 'Close'),
          ),
        ),
      );

      final tapIssues = report.issuesForRule(A11yRule.tapTargetSize);
      expect(tapIssues, hasLength(1));
      expect(tapIssues.first.widgetType, 'GestureDetector');
      expect(report.passed, isFalse);
    });

    testWidgets('flags undersized InkWell', (tester) async {
      final report = await auditWidget(
        tester,
        InkWell(
          onTap: () {},
          child: const SizedBox(
            width: 60,
            height: 32,
            child: Text('Go'),
          ),
        ),
      );

      final tapIssues = report.issuesForRule(A11yRule.tapTargetSize);
      expect(tapIssues, hasLength(1));
      expect(tapIssues.first.widgetType, 'InkWell');
    });

    testWidgets('flags undersized Semantics(button: true) once',
        (tester) async {
      final report = await auditWidget(
        tester,
        Semantics(
          button: true,
          label: 'Confirm',
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 24, height: 24),
          ),
        ),
      );

      final tapIssues = report.issuesForRule(A11yRule.tapTargetSize);
      expect(tapIssues, hasLength(1));
      expect(tapIssues.first.widgetType, 'Semantics');
      expect(report.issuesForRule(A11yRule.missingSemanticsLabel), isEmpty);
    });

    testWidgets('passes interactive control meeting 48x48 minimum',
        (tester) async {
      final report = await auditWidget(
        tester,
        Semantics(
          button: true,
          label: 'Accept',
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 48, height: 48),
          ),
        ),
      );

      expect(report.issues, isEmpty);
      expect(report.passed, isTrue);
    });
  });

  group('Missing semantics label detection', () {
    testWidgets('flags icon-only IconButton without tooltip or label',
        (tester) async {
      final report = await auditWidget(
        tester,
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.delete),
        ),
      );

      final labelIssues = report.issuesForRule(A11yRule.missingSemanticsLabel);
      expect(labelIssues, hasLength(1));
      expect(labelIssues.first.widgetType, 'IconButton');
    });

    testWidgets('passes IconButton with tooltip', (tester) async {
      final report = await auditWidget(
        tester,
        IconButton(
          tooltip: 'Delete item',
          onPressed: () {},
          icon: const Icon(Icons.delete),
        ),
      );

      expect(report.issuesForRule(A11yRule.missingSemanticsLabel), isEmpty);
    });

    testWidgets('passes GestureDetector with ancestor Semantics label',
        (tester) async {
      final report = await auditWidget(
        tester,
        Semantics(
          label: 'Open settings',
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.settings),
            ),
          ),
        ),
      );

      expect(report.issuesForRule(A11yRule.missingSemanticsLabel), isEmpty);
    });

    testWidgets('flags GestureDetector when child text is excluded',
        (tester) async {
      final report = await auditWidget(
        tester,
        GestureDetector(
          onTap: () {},
          child: const SizedBox(
            width: 80,
            height: 48,
            child: ExcludeSemantics(child: Text('Hidden label')),
          ),
        ),
      );

      expect(
        report.issuesForRule(A11yRule.missingSemanticsLabel),
        hasLength(1),
      );
    });
  });

  group('Contrast ratio detection', () {
    testWidgets('flags low-contrast Text inside ColoredBox', (tester) async {
      final report = await auditWidget(
        tester,
        const ColoredBox(
          color: Colors.white,
          child: Text(
            'Hard to read',
            style: TextStyle(color: Color(0xFFBDBDBD), fontSize: 14),
          ),
        ),
      );

      final contrastIssues = report.issuesForRule(A11yRule.contrastRatio);
      expect(contrastIssues, hasLength(1));
      expect(contrastIssues.first.widgetType, 'Text');
      expect(contrastIssues.first.message, contains('Hard to read'));
    });

    testWidgets('flags low-contrast Text inside DecoratedBox', (tester) async {
      final report = await auditWidget(
        tester,
        const DecoratedBox(
          decoration: BoxDecoration(color: Color(0xFF1E1E1E)),
          child: Text(
            'Dark on dark',
            style: TextStyle(color: Color(0xFF333333), fontSize: 14),
          ),
        ),
      );

      final contrastIssues = report.issuesForRule(A11yRule.contrastRatio);
      expect(contrastIssues, hasLength(1));
    });

    testWidgets('composites translucent background over opaque ancestor',
        (tester) async {
      final report = await auditWidget(
        tester,
        ColoredBox(
          color: Colors.black,
          child: ColoredBox(
            color: Colors.white.withAlpha(230),
            child: const Text(
              'Light gray on blended light',
              style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 14),
            ),
          ),
        ),
      );

      expect(report.issuesForRule(A11yRule.contrastRatio), hasLength(1));
    });

    testWidgets('passes high-contrast Text and large text AA threshold',
        (tester) async {
      final report = await auditWidget(
        tester,
        const ColoredBox(
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Clear body copy',
                style: TextStyle(color: Color(0xFF212121), fontSize: 14),
              ),
              Text(
                'Large heading',
                style: TextStyle(color: Color(0xFF949494), fontSize: 24),
              ),
            ],
          ),
        ),
      );

      expect(report.issuesForRule(A11yRule.contrastRatio), isEmpty);
    });
  });

  group('Text scale overflow sweep (1.0x / 1.5x / 2.0x)', () {
    testWidgets('detects truncation at larger text scales', (tester) async {
      const sample = SizedBox(
        width: 140,
        child: Text(
          'Accessibility Check',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 14, color: Colors.black),
        ),
      );

      // Build explicit container with white background for clean contrast too.
      const widget = ColoredBox(color: Colors.white, child: sample);

      final report10 = await auditWidget(tester, widget, textScale: 1.0);
      final report15 = await auditWidget(tester, widget, textScale: 1.5);
      final report20 = await auditWidget(tester, widget, textScale: 2.0);

      // At 1.0x the label may already fit; at 2.0x it definitely exceeds maxLines.
      expect(report20.issuesForRule(A11yRule.textScaleOverflow), isNotEmpty);
      expect(
        report15.issuesForRule(A11yRule.textScaleOverflow).length +
            report20.issuesForRule(A11yRule.textScaleOverflow).length,
        greaterThanOrEqualTo(
          report10.issuesForRule(A11yRule.textScaleOverflow).length + 1,
        ),
      );
    });
  });
}
