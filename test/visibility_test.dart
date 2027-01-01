import 'dart:async';

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A control that is too small, to see whether it is audited.
Widget _bad() =>
    GestureDetector(onTap: () {}, child: const SizedBox(width: 20, height: 20, child: Text('a')));

/// Like `IndexedStack` since Flutter 3.50, which puts no render object around its pages.
class _PlainIndexedStack extends Stack {
  const _PlainIndexedStack({super.children});

  @override
  RenderIndexedStack createRenderObject(BuildContext context) =>
      RenderIndexedStack(textDirection: TextDirection.ltr);
}

Future<int> _count(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pumpAndSettle();
  return const A11yAuditor().audit(tester.element(find.byType(Scaffold))).issues.length;
}

void main() {
  final hidden = <String, Widget Function()>{
    'Offstage': () => Offstage(child: _bad()),
    'Visibility': () => Visibility(visible: false, child: _bad()),
    'Visibility that keeps its size': () => Visibility.maintain(visible: false, child: _bad()),
    'FadeTransition at 0': () =>
        FadeTransition(opacity: const AlwaysStoppedAnimation(0), child: _bad()),
    'IndexedStack page not shown': () => IndexedStack(children: [const SizedBox(), _bad()]),
    'IndexedStack page without a wrapper': () =>
        _PlainIndexedStack(children: [const SizedBox(), _bad()]),
    'next page of a PageView': () => PageView(children: [const SizedBox(), _bad()]),
    'SliverOpacity 0': () => CustomScrollView(
          slivers: [SliverOpacity(opacity: 0, sliver: SliverToBoxAdapter(child: _bad()))],
        ),
    'SliverOffstage': () => CustomScrollView(
          slivers: [SliverOffstage(sliver: SliverToBoxAdapter(child: _bad()))],
        ),
    'cache area of a list': () => ListView(children: [const SizedBox(height: 650), _bad()]),
    'outside a clip': () => ClipRect(
          child: SizedBox(
            width: 100,
            height: 100,
            child: Stack(children: [Positioned(left: 150, child: _bad())]),
          ),
        ),
  };

  for (final entry in hidden.entries) {
    testWidgets('not audited: ${entry.key}', (tester) async {
      expect(await _count(tester, entry.value()), 0);
    });
  }

  testWidgets('a kept alive list item that is scrolled away is not audited', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _count(
      tester,
      ListView(
        controller: controller,
        children: [_KeepAlive(child: _bad()), const SizedBox(height: 5000)],
      ),
    );
    controller.jumpTo(3000);
    await tester.pumpAndSettle();
    expect(find.byType(GestureDetector, skipOffstage: false), findsWidgets);
    expectAccessible();
  });

  testWidgets('a hidden Cupertino tab is not audited', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CupertinoTabScaffold(
          tabBar: CupertinoTabBar(
            items: const [
              BottomNavigationBarItem(icon: Icon(CupertinoIcons.home), label: 'one'),
              BottomNavigationBarItem(icon: Icon(CupertinoIcons.add), label: 'two'),
            ],
          ),
          tabBuilder: (_, i) => Material(child: Center(child: i == 0 ? _bad() : const Text('ok'))),
        ),
      ),
    );
    expect(expectAccessible, throwsA(isA<A11yAuditFailure>()));
    await tester.tap(find.text('two'));
    await tester.pumpAndSettle();
    expectAccessible();
  });

  testWidgets('auditing in the middle of a route change does not throw', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: _bad())));
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: _bad()))),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      const A11yAuditor().audit(tester.element(find.byType(MaterialApp)));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a dialog in a nested navigator hides only that part', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              _bad(),
              Expanded(
                child: Navigator(
                  key: key,
                  onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _bad()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    unawaited(
      key.currentState!.push(
        DialogRoute<void>(
          context: key.currentContext!,
          builder: (_) => const Dialog(child: Text('in the corner')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final report = const A11yAuditor().audit(tester.element(find.byType(MaterialApp)));
    expect(report.issuesForRule(A11yRule.tapTargetSize), hasLength(1));
  });
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
