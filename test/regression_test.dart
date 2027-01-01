import 'dart:async';
import 'dart:ui' as ui;

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _faint = Color(0xFFCCCCCC);

Future<A11yAuditReport> _audit(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(MaterialApp(home: home));
  await tester.pumpAndSettle();
  return _auditAll(tester);
}

A11yAuditReport _auditAll(WidgetTester tester) =>
    const A11yAuditor().audit(tester.element(find.byType(MaterialApp)));

Widget _page(Widget child) => Scaffold(
      backgroundColor: Colors.white,
      body: Center(child: child),
    );

List<A11yIssue> _contrast(A11yAuditReport r) => r.issuesForRule(A11yRule.contrastRatio);
List<A11yIssue> _tap(A11yAuditReport r) => r.issuesForRule(A11yRule.tapTargetSize);
List<A11yIssue> _label(A11yAuditReport r) => r.issuesForRule(A11yRule.missingSemanticsLabel);
List<A11yIssue> _scale(A11yAuditReport r) => r.issuesForRule(A11yRule.textScaleOverflow);

Widget _small({Widget child = const Icon(Icons.add, size: 12)}) =>
    GestureDetector(onTap: () {}, child: SizedBox(width: 24, height: 24, child: child));

void main() {
  group('contrast', () {
    testWidgets('colour from the theme is checked', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(textTheme: const TextTheme(bodyMedium: TextStyle(color: _faint))),
          home: _page(const Text('theme colour')),
        ),
      );
      expect(_contrast(_auditAll(tester)), hasLength(1));
    });

    testWidgets('colour from DefaultTextStyle is checked', (tester) async {
      final r = await _audit(
        tester,
        _page(const DefaultTextStyle(style: TextStyle(color: _faint), child: Text('inherited'))),
      );
      expect(_contrast(r), hasLength(1));
    });

    testWidgets('RichText span with its own colour is checked', (tester) async {
      final r = await _audit(
        tester,
        _page(
          const Text.rich(
            TextSpan(
              style: TextStyle(color: Colors.black),
              children: [TextSpan(text: 'faint span', style: TextStyle(color: _faint))],
            ),
          ),
        ),
      );
      expect(_contrast(r), hasLength(1));
    });

    testWidgets('translucent colour is composited over what is behind', (tester) async {
      final r = await _audit(
        tester,
        _page(
          const ColoredBox(
            color: Color(0x0D000000),
            child: Text('readable', style: TextStyle(color: Colors.black)),
          ),
        ),
      );
      expect(_contrast(r), isEmpty);
    });

    testWidgets('gradient background is not guessed', (tester) async {
      final r = await _audit(
        tester,
        _page(
          const DecoratedBox(
            decoration:
                BoxDecoration(gradient: LinearGradient(colors: [Colors.black, Colors.blue])),
            child: Text('on gradient', style: TextStyle(color: Colors.white)),
          ),
        ),
      );
      expect(_contrast(r), isEmpty);
    });

    testWidgets('picture behind text in a Stack is not guessed', (tester) async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint());
      final image = recorder.endRecording().toImageSync(1, 1);
      final r = await _audit(
        tester,
        _page(
          Stack(
            children: [
              Positioned.fill(child: RawImage(image: image, fit: BoxFit.fill)),
              const Text('over a photo', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
      expect(_contrast(r), isEmpty);
    });

    testWidgets('disabled button text is exempt', (tester) async {
      final r = await _audit(
        tester,
        _page(
          ElevatedButton(
            onPressed: null,
            child: const Text('off', style: TextStyle(color: _faint)),
          ),
        ),
      );
      expect(_contrast(r), isEmpty);
    });

    testWidgets('dimmed text is measured as painted', (tester) async {
      final r = await _audit(
        tester,
        _page(
            const Opacity(opacity: 0.2, child: Text('dim', style: TextStyle(color: Colors.black)))),
      );
      expect(_contrast(r), hasLength(1));
    });

    testWidgets('AAA threshold uses 4.5 for large text', (tester) async {
      expect(
        checkContrast(const Color(0xFF666666), Colors.white, minContrastRatio: 7, largeText: true),
        isNull,
      );
    });

    test('14 pt bold is large text', () {
      expect(isLargeWcagText(fontSize: 14 * 4 / 3, fontWeight: FontWeight.bold), isTrue);
    });
  });

  group('hidden content', () {
    final bad = Text('hidden', style: const TextStyle(color: _faint), key: UniqueKey());

    testWidgets('Opacity 0', (tester) async {
      final r = await _audit(
        tester,
        _page(Opacity(opacity: 0, child: Column(children: [_small(), bad]))),
      );
      expect(r.issues, isEmpty);
    });

    testWidgets('page behind a pushed route', (tester) async {
      await tester.pumpWidget(MaterialApp(home: _page(_small())));
      unawaited(
        tester.state<NavigatorState>(find.byType(Navigator)).push(
              MaterialPageRoute<void>(builder: (_) => _page(const Text('top'))),
            ),
      );
      await tester.pumpAndSettle();
      expect(_auditAll(tester).issues, isEmpty);
    });

    testWidgets('page behind a dialog', (tester) async {
      await tester.pumpWidget(MaterialApp(home: _page(_small())));
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(Scaffold)),
          builder: (_) => const AlertDialog(content: Text('hello')),
        ),
      );
      await tester.pumpAndSettle();
      expect(_auditAll(tester).issues, isEmpty);
    });

    testWidgets('list items scrolled out of view', (tester) async {
      final r = await _audit(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [const SizedBox(height: 2000), _small()]),
          ),
        ),
      );
      expect(r.issues, isEmpty);
    });
  });

  group('tap targets', () {
    testWidgets('Transform.scale shrinks the target', (tester) async {
      final r = await _audit(
        tester,
        _page(Transform.scale(
            scale: 0.5,
            child: IconButton(tooltip: 'x', onPressed: () {}, icon: const Icon(Icons.add)))),
      );
      expect(_tap(r), hasLength(1));
    });

    testWidgets('small button inside a large GestureDetector is still checked', (tester) async {
      final r = await _audit(
        tester,
        _page(
          GestureDetector(
            onTap: () {},
            child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Card'), _small()]),
          ),
        ),
      );
      expect(_tap(r), hasLength(2)); // The card is only 44 wide; the icon 24.
    });

    testWidgets('trailing control of a ListTile is checked', (tester) async {
      final r = await _audit(
        tester,
        Scaffold(
          body: ListTile(title: const Text('Row'), onTap: () {}, trailing: _small()),
        ),
      );
      expect(_tap(r), hasLength(1));
    });

    testWidgets('padded chip is a large enough target', (tester) async {
      final r = await _audit(tester, _page(ActionChip(label: const Text('Go'), onPressed: () {})));
      expect(_tap(r), isEmpty);
    });

    testWidgets('ignored pointer is not a target', (tester) async {
      final r = await _audit(tester, _page(IgnorePointer(child: _small())));
      expect(r.issues, isEmpty);
    });
  });

  group('labels', () {
    testWidgets('a label above two buttons names neither', (tester) async {
      final r = await _audit(
        tester,
        _page(
          Semantics(
            label: 'Toolbar',
            child: Row(
              children: [
                IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
                IconButton(onPressed: () {}, icon: const Icon(Icons.remove)),
              ],
            ),
          ),
        ),
      );
      expect(_label(r), hasLength(2));
    });

    testWidgets('MergeSemantics gives the control its neighbour text', (tester) async {
      final r = await _audit(
        tester,
        _page(
          MergeSemantics(
            child: Row(children: [const Text('Wi-Fi'), Switch(value: true, onChanged: (_) {})]),
          ),
        ),
      );
      expect(_label(r), isEmpty);
    });

    testWidgets('a hint alone is not a name', (tester) async {
      final r = await _audit(
        tester,
        _page(Semantics(hint: 'double tap', child: _small(child: const SizedBox()))),
      );
      expect(_label(r), hasLength(1));
    });

    testWidgets('a text field is not an unnamed control', (tester) async {
      final r = await _audit(
        tester,
        _page(const TextField(decoration: InputDecoration(labelText: 'Name'))),
      );
      expect(r.issues, isEmpty);
    });
  });

  group('text scale', () {
    testWidgets('a deliberate ellipsis at 1.0x is fine', (tester) async {
      final r = await _audit(
        tester,
        _page(
          const SizedBox(
            width: 80,
            child: Text(
              'A very long file name.txt',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
      expect(_scale(r), isEmpty);
    });

    testWidgets('softWrap: false cut off at the side is reported', (tester) async {
      final r = await _audit(
        tester,
        _page(const SizedBox(width: 60, child: Text('no wrapping at all here', softWrap: false))),
      );
      expect(_scale(r), hasLength(1));
    });

    testWidgets('text cut by a maximum height is reported', (tester) async {
      final r = await _audit(
        tester,
        _page(
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 20, maxWidth: 60),
            child: const Text('several lines of text that cannot fit'),
          ),
        ),
      );
      expect(_scale(r), hasLength(1));
    });
  });

  group('overlay', () {
    Widget app(Widget child, {bool? enabled, void Function(A11yAuditReport)? onReport}) =>
        MaterialApp(
          home: enabled == null
              ? A11yOverlay(onReport: onReport, child: child)
              : A11yOverlay(enabled: enabled, onReport: onReport, child: child),
        );

    testWidgets('audits again when the screen changes by itself', (tester) async {
      final show = ValueNotifier(false);
      A11yAuditReport? report;
      await tester.pumpWidget(
        app(
          ValueListenableBuilder(
            valueListenable: show,
            builder: (_, v, __) => _page(v ? _small() : const Text('ok')),
          ),
          onReport: (r) => report = r,
        ),
      );
      await tester.pumpAndSettle();
      expect(report!.issues, isEmpty);
      show.value = true;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(report!.issues, isNotEmpty);
    });

    testWidgets('turning it off keeps the state of the app', (tester) async {
      await tester.pumpWidget(app(const _Counter(), enabled: true));
      await tester.tap(find.text('count 0'));
      await tester.pump();
      await tester.pumpWidget(app(const _Counter(), enabled: false));
      expect(find.text('count 1'), findsOneWidget);
    });

    testWidgets('taps reach the app away from the badge', (tester) async {
      await tester.pumpWidget(app(const _Counter()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('count 0'));
      await tester.pump();
      expect(find.text('count 1'), findsOneWidget);
    });

    testWidgets('works above MaterialApp', (tester) async {
      await tester.pumpWidget(A11yOverlay(child: MaterialApp(home: _page(_small()))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('a11y_overlay_badge')), findsOneWidget);
    });
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int n = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(onPressed: () => setState(() => n++), child: Text('count $n')),
        ),
      );
}
