import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:accessibility_inspector_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the screen with mistakes breaks every rule, the fixed one none', (tester) async {
    tester.view.physicalSize = const Size(430, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DemoApp());
    await tester.pumpAndSettle();

    final page = tester.element(find.byType(OrderPage));
    final report = const A11yAuditor().audit(page);
    for (final rule in A11yRule.values) {
      expect(report.issuesForRule(rule), isNotEmpty, reason: rule.name);
    }

    await tester.tap(find.text('Fixed'));
    await tester.pumpAndSettle();
    expectAccessible();
    // Only what is on screen is audited, so look at the rest too.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expectAccessible();
  });
}
