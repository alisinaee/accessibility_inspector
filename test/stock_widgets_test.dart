import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the auditor says must agree with Flutter, and stock widgets must not be reported.
void main() {
  Widget button() => IconButton(onPressed: () {}, icon: const Icon(Icons.add));
  Widget gesture() => GestureDetector(onTap: () {}, child: const SizedBox(width: 60, height: 60));

  final cases = <String, Widget>{
    'label above IconButton': Semantics(label: 'x', child: button()),
    'label above GestureDetector': Semantics(label: 'x', child: gesture()),
    'label above padding': Semantics(
      label: 'x',
      child: Padding(padding: const EdgeInsets.all(2), child: gesture()),
    ),
    'label above a column': Semantics(
      label: 'x',
      child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('t'), gesture()]),
    ),
    'label inside GestureDetector': GestureDetector(
      onTap: () {},
      child: Semantics(label: 'x', child: const SizedBox(width: 60, height: 60)),
    ),
    'text inside GestureDetector': GestureDetector(
      onTap: () {},
      child: const SizedBox(width: 60, height: 60, child: Text('hi')),
    ),
    'tooltip above GestureDetector': Tooltip(message: 'x', child: gesture()),
    'tooltip above IconButton': Tooltip(message: 'x', child: button()),
    'label above FAB': Semantics(
      label: 'x',
      child: FloatingActionButton(onPressed: () {}, child: const Icon(Icons.add)),
    ),
    'label above Checkbox': Semantics(label: 'x', child: Checkbox(value: true, onChanged: (_) {})),
    'label above Switch': Semantics(label: 'x', child: Switch(value: true, onChanged: (_) {})),
    'label above ElevatedButton': Semantics(
      label: 'x',
      child: ElevatedButton(onPressed: () {}, child: const Icon(Icons.add)),
    ),
    'MergeSemantics': MergeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('t'), button()]),
    ),
    'Semantics that excludes its children': Semantics(
      button: true,
      label: 'x',
      onTap: () {},
      excludeSemantics: true,
      child: gesture(),
    ),
  };

  for (final entry in cases.entries) {
    testWidgets('names controls like labeledTapTargetGuideline: ${entry.key}', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: entry.value))));
      await tester.pumpAndSettle();
      final flutter = await labeledTapTargetGuideline.evaluate(tester);
      final report = const A11yAuditor().audit(tester.element(find.byType(Scaffold)));
      expect(report.issuesForRule(A11yRule.missingSemanticsLabel).isEmpty, flutter.passed);
      semantics.dispose();
    });
  }

  for (final brightness in Brightness.values) {
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: brightness),
    );

    testWidgets('app bar, tabs, navigation bar and FAB, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: DefaultTabController(
            length: 2,
            child: Scaffold(
              appBar: AppBar(
                title: const Text('Title'),
                actions: [
                  IconButton(tooltip: 'Search', onPressed: () {}, icon: const Icon(Icons.search)),
                ],
                bottom: const TabBar(tabs: [Tab(text: 'One'), Tab(text: 'Two')]),
              ),
              drawer: const Drawer(),
              floatingActionButton: FloatingActionButton(
                tooltip: 'Add',
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
              bottomNavigationBar: NavigationBar(
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
                  NavigationDestination(icon: Icon(Icons.person), label: 'Me'),
                ],
              ),
              body: const Text('body'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectAccessible();
    });

    testWidgets('form controls, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const TextField(
                  decoration: InputDecoration(labelText: 'Name', helperText: 'help'),
                ),
                TextFormField(
                  decoration: InputDecoration(
                    suffixIcon: IconButton(
                      tooltip: 'Clear',
                      onPressed: () {},
                      icon: const Icon(Icons.clear),
                    ),
                  ),
                ),
                CheckboxListTile(title: const Text('Check'), value: true, onChanged: (_) {}),
                SwitchListTile(title: const Text('Switch'), value: true, onChanged: (_) {}),
                RadioListTile<int>(
                  title: const Text('Radio'),
                  value: 1,
                  groupValue: 1,
                  onChanged: (_) {},
                ),
                Slider(value: 0.5, onChanged: (_) {}, label: 'volume'),
                DropdownButton<int>(
                  value: 1,
                  onChanged: (_) {},
                  items: const [DropdownMenuItem(value: 1, child: Text('one'))],
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('a')),
                    ButtonSegment(value: 2, label: Text('b')),
                  ],
                  selected: const {1},
                  onSelectionChanged: (_) {},
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(label: const Text('filter'), selected: true, onSelected: (_) {}),
                    ChoiceChip(label: const Text('choice'), selected: false, onSelected: (_) {}),
                    InputChip(label: const Text('input'), onDeleted: () {}, onPressed: () {}),
                    const Chip(label: Text('plain')),
                  ],
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.info),
                    title: const Text('Card'),
                    subtitle: const Text('Subtitle'),
                    onTap: () {},
                  ),
                ),
                const ExpansionTile(title: Text('Expand')),
                FilledButton(onPressed: () {}, child: const Text('Filled')),
                const FilledButton(onPressed: null, child: Text('Disabled')),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('Outlined'),
                ),
                TextButton(onPressed: () {}, child: const Text('Text')),
                CupertinoButton(
                  onPressed: () {},
                  padding: const EdgeInsets.all(20),
                  child: const Text('Cupertino'),
                ),
                PopupMenuButton<int>(itemBuilder: (_) => const []),
                const SelectableText('selectable'),
                const Badge(label: Text('3'), child: Icon(Icons.mail)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectAccessible();
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expectAccessible();
    });
  }

  testWidgets('CupertinoSwitch without a label is reported', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(child: Center(child: CupertinoSwitch(value: true, onChanged: (_) {}))),
      ),
    );
    final report = const A11yAuditor().audit(tester.element(find.byType(Material)));
    expect(report.issuesForRule(A11yRule.missingSemanticsLabel), hasLength(1));
  });

  testWidgets('an open drawer hides the page behind it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(),
          drawer: const Drawer(child: Text('menu')),
          body: const Text('behind', style: TextStyle(color: Color(0xFFEEEEEE))),
        ),
      ),
    );
    expect(expectAccessible, throwsA(isA<A11yAuditFailure>()));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expectAccessible();
  });
}
