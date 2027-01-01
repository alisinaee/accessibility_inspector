# accessibility_inspector

Lightweight Flutter accessibility auditor and live debug overlay checking WCAG 2.1 contrast, tap target sizes, semantics labels, and text-scale overflows.

## Features

- **WCAG 2.1 contrast utilities**: `relativeLuminance`, `contrastRatio`, `meetsWcagAA`, `meetsWcagAAA`, and `isLargeWcagText`.
- **Widget-tree auditor**: `A11yAuditor` scans rendered descendants for undersized tap targets, missing semantics labels, explicit text contrast failures against detectable ancestor backgrounds (`ColoredBox`, `DecoratedBox`, `Material`), and text truncation/clipping under text scaling.
- **Live debug overlay**: `A11yOverlay` highlights violations with color-coded bounding boxes and a toggleable HUD counter badge and summary panel.
- **Test-framework-agnostic assertions**: `checkMinTapTarget`, `checkContrast`, `checkHasSemanticsLabel`, and `expectCleanA11yReport` with zero runtime dependency on `flutter_test`.

## Installation

```yaml
dependencies:
  accessibility_inspector: ^0.1.0
```

## Quick Start

### 1. Wrap a screen with `A11yOverlay`

```dart
import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: A11yOverlay(
        enabled: kDebugMode,
        child: MyHomePage(),
      ),
    );
  }
}
```

Tap the floating counter badge to open the summary panel, toggle highlight boxes, or trigger a re-scan. When `enabled` is `false`, `A11yOverlay` returns `child` directly with no overlay overhead.

### 2. Run `A11yAuditor` in widget tests (including text-scale sweeps)

```dart
import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('screen passes accessibility checks up to 2.0x text scale', (tester) async {
    for (final scale in [1.0, 1.5, 2.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const Scaffold(
              body: MyHomePage(),
            ),
          ),
        ),
      );

      final context = tester.element(find.byType(MyHomePage));
      final report = const A11yAuditor().audit(context);
      expectCleanA11yReport(report);
    }
  });
}
```

### 3. Check WCAG 2.1 contrast directly

```dart
final ratio = contrastRatio(const Color(0xFF767676), Colors.white); // ~4.54
final passesAA = meetsWcagAA(const Color(0xFF767676), Colors.white); // true
final passesAAA = meetsWcagAAA(const Color(0xFF767676), Colors.white); // false
```

### 4. Standalone assertion helpers

```dart
final tapIssue = checkMinTapTarget(const Size(32, 48));
final contrastIssue = checkContrast(const Color(0xFFBDBDBD), Colors.white);
final labelIssue = checkHasSemanticsLabel(null, widgetType: 'IconButton');
```

## API Overview

| Symbol | Purpose |
| --- | --- |
| `A11ySeverity` | `warning` or `error` severity level |
| `A11yRule` | `tapTargetSize`, `missingSemanticsLabel`, `contrastRatio`, `textScaleOverflow` |
| `A11yIssue` | Immutable finding with rule, severity, bounds, widget type, message, and suggested fix |
| `A11yAuditReport` | Immutable report with `issues`, `errors`, `warnings`, `passed`, and `issuesForRule` |
| `A11yAuditor` | Scans a `BuildContext` subtree for accessibility violations |
| `A11yOverlay` | Live debug overlay with color-coded bounds and toggleable HUD badge |
| `A11yAuditFailure` | Exception thrown by `expectCleanA11yReport` |

## Limitations

- Contrast checks only evaluate `Text` widgets with an explicit `style?.color` (or `textSpan?.style?.color`) and a detectable ancestor `ColoredBox`, `DecoratedBox(BoxDecoration)`, or `Material` background color. Gradients, images, and custom-painted backgrounds are not inferred.
- Interactive detection avoids double-reporting internal sub-widgets of common Material controls (for example, `IconButton` wrapping `InkResponse`).

## License

MIT License. Copyright (c) 2026 Ali Sinaee.
