// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('A11yOverlay', () {
    testWidgets('renders HUD badge with count and toggles summary panel',
        (tester) async {
      A11yAuditReport? latestReport;

      await tester.pumpWidget(
        MaterialApp(
          home: A11yOverlay(
            onReport: (report) => latestReport = report,
            child: Scaffold(
              body: Column(
                children: [
                  GestureDetector(
                    onTap: () {},
                    child: const SizedBox(
                      width: 24,
                      height: 24,
                      child: Icon(Icons.add),
                    ),
                  ),
                  const ColoredBox(
                    color: Colors.white,
                    child: Text(
                      'Too faint',
                      style: TextStyle(color: Color(0xFFD0D0D0), fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(latestReport, isNotNull);
      // 1 tap target + 1 missing label + 1 contrast = 3 issues.
      expect(latestReport!.issues, hasLength(3));
      expect(find.byKey(const ValueKey('a11y_overlay_badge')), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byKey(const ValueKey('a11y_overlay_summary')), findsNothing);

      // Tap HUD badge to open summary panel.
      await tester.tap(find.byKey(const ValueKey('a11y_overlay_badge')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('a11y_overlay_summary')),
        findsOneWidget,
      );
      expect(find.text('A11y Audit: Issues'), findsOneWidget);
      expect(find.text('Tap targets'), findsOneWidget);
      expect(find.text('Semantics labels'), findsOneWidget);
      expect(find.text('Contrast ratio'), findsOneWidget);

      // Toggle highlight boxes button inside panel.
      expect(find.text('Hide boxes'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('a11y_overlay_toggle_highlights')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Show boxes'), findsOneWidget);

      // Re-scan button keeps panel open and preserves accurate report.
      await tester.tap(find.byKey(const ValueKey('a11y_overlay_rescan')));
      await tester.pumpAndSettle();
      expect(latestReport!.issues, hasLength(3));

      // Tap badge again to collapse summary panel.
      await tester.tap(find.byKey(const ValueKey('a11y_overlay_badge')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('a11y_overlay_summary')), findsNothing);
    });

    testWidgets('shows zero-issue badge for accessible screen', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: A11yOverlay(
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {},
                  child: const Text('Continue'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('a11y_overlay_badge')), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('returns child directly when enabled is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: A11yOverlay(
            enabled: false,
            child: Scaffold(
              body: GestureDetector(
                onTap: () {},
                child: const SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('a11y_overlay_badge')), findsNothing);
      expect(find.byKey(const ValueKey('a11y_overlay_summary')), findsNothing);
    });
  });
}
