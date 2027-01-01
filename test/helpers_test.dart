import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _faint = TextStyle(color: Color(0xFFDDDDDD));

Widget _app(Widget body) => MaterialApp(home: Scaffold(body: Center(child: body)));

Widget _small() =>
    GestureDetector(onTap: () {}, child: const SizedBox(width: 20, height: 20, child: Text('a')));

Matcher _failsWith(int count) =>
    throwsA(isA<A11yAuditFailure>().having((f) => f.report.issues.length, 'issues', count));

void main() {
  testWidgets('expectAccessible audits the whole app', (tester) async {
    await tester.pumpWidget(_app(const Text('faint', style: _faint)));
    expect(expectAccessible, _failsWith(1));
    await tester.pumpWidget(_app(const Text('fine')));
    expectAccessible();
  });

  testWidgets('expectAccessible can audit one part', (tester) async {
    await tester.pumpWidget(
      _app(Column(children: [
        const Text('faint', style: _faint),
        ElevatedButton(onPressed: () {}, child: const Text('ok'))
      ])),
    );
    expectAccessible(context: tester.element(find.byType(ElevatedButton)));
  });

  testWidgets('A11yIgnore skips one widget', (tester) async {
    await tester.pumpWidget(_app(A11yIgnore(child: _small())));
    expectAccessible();
  });

  testWidgets('A11yIgnore skips one rule and keeps the others', (tester) async {
    await tester.pumpWidget(
      _app(
        A11yIgnore(
          rules: const {A11yRule.tapTargetSize},
          child: Column(children: [_small(), const Text('faint', style: _faint)]),
        ),
      ),
    );
    expect(expectAccessible, _failsWith(1));
  });

  testWidgets('ignoredRules turns a rule off', (tester) async {
    await tester.pumpWidget(_app(_small()));
    expectAccessible(auditor: const A11yAuditor(ignoredRules: {A11yRule.tapTargetSize}));
  });

  testWidgets('a highlighted span is measured on its highlight', (tester) async {
    await tester.pumpWidget(
      _app(
        const Text(
          'white on black',
          style: TextStyle(color: Colors.white, backgroundColor: Colors.black),
        ),
      ),
    );
    expectAccessible();
  });

  testWidgets('custom painted background is not guessed', (tester) async {
    await tester.pumpWidget(
      _app(CustomPaint(painter: _Fill(), child: const Text('unknown', style: _faint))),
    );
    expectAccessible();
  });

  testWidgets('a large text scale that cuts an ellipsis is reported', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 200,
          child: Text('Opening hours', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    expect(expectAccessible, _failsWith(1));
  });

  group('overlay', () {
    testWidgets('calls onReport only when the report changes', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => A11yOverlay(onReport: (_) => calls++, child: child!),
          home: const Scaffold(body: CircularProgressIndicator()),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(calls, 1);
    });

    testWidgets('follows scrolling', (tester) async {
      A11yAuditReport? report;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => A11yOverlay(onReport: (r) => report = r, child: child!),
          home: Scaffold(
            body: ListView(children: [const SizedBox(height: 900), Center(child: _small())]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(report!.issues, isEmpty);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(report!.issues, hasLength(1));
    });

    testWidgets('a badge at the bottom stays put when the panel opens', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => A11yOverlay(badgeAlignment: Alignment.bottomRight, child: child!),
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
      final badge = find.byKey(const ValueKey('a11y_overlay_badge'));
      final before = tester.getRect(badge);
      await tester.tap(badge);
      await tester.pumpAndSettle();
      expect(tester.getRect(badge), before);
    });

    testWidgets('does nothing when disabled', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: A11yOverlay(enabled: false, onReport: (_) => calls++, child: _small()),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 0);
      expect(find.byKey(const ValueKey('a11y_overlay_badge')), findsNothing);
    });

    testWidgets('its own text has no underline inside MaterialApp.builder', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => A11yOverlay(child: child!),
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
      final badge = tester.widget<RichText>(
        find.descendant(of: find.text('0'), matching: find.byType(RichText)),
      );
      expect(badge.text.style!.decoration, TextDecoration.none);
    });

    testWidgets('reports an auditor error and keeps the app running', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: A11yOverlay(auditor: _Broken(), child: Text('app'))),
      );
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('app'), findsOneWidget);
    });
  });
}

class _Broken extends A11yAuditor {
  const _Broken();

  @override
  A11yAuditReport audit(
    BuildContext context, {
    double minTapTarget = 48,
    double minContrastRatio = 4.5,
  }) =>
      throw StateError('boom');
}

class _Fill extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);

  @override
  bool shouldRepaint(_Fill oldDelegate) => false;
}
