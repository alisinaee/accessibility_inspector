<h1 align="center">accessibility_inspector</h1>

<p align="center">
  <b>See accessibility problems while you build your Flutter app.</b><br>
  A live overlay and a one-line widget test for contrast, tap targets, labels and cut off text.
</p>

<p align="center">
  <a href="https://pub.dev/packages/accessibility_inspector"><img src="https://img.shields.io/pub/v/accessibility_inspector?label=pub&color=2563EB" alt="pub version"></a>
  <a href="https://pub.dev/packages/accessibility_inspector/score"><img src="https://img.shields.io/pub/points/accessibility_inspector" alt="pub points"></a>
  <a href="https://pub.dev/packages/accessibility_inspector/score"><img src="https://img.shields.io/pub/likes/accessibility_inspector" alt="pub likes"></a>
  <a href="https://github.com/alisinaee/accessibility_inspector/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/accessibility_inspector/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/platforms-android%20%7C%20ios%20%7C%20web%20%7C%20macos%20%7C%20windows%20%7C%20linux-blue" alt="platforms">
  <a href="https://github.com/alisinaee/accessibility_inspector/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
  <a href="https://alisinaee.github.io/packages/"><img src="https://img.shields.io/badge/more%20packages-Ali%20Sinaee-2563EB?logo=dart&logoColor=white" alt="More Flutter & Dart packages by Ali Sinaee"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/accessibility_inspector/main/screenshots/demo.gif" alt="The overlay marks twelve problems, opens its summary, and shows none after the screen is fixed" width="360">
</p>

<p align="center">
  <b><a href="https://alisinaee.github.io/accessibility_inspector/">Try the live demo</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/packages/">More Flutter packages</a></b>
</p>

## Why

Accessibility mistakes are easy to miss on your own phone.

| | Without this package | With it |
| --- | --- | --- |
| Faint text from your theme | You may not notice | A box on screen |
| A 24 px icon button without a name | A user finds it | A failing test |

## Contents

- [Quick start](#quick-start)
- [Recipes](#recipes)
- [What is checked](#what-is-checked)
- [Troubleshooting](#troubleshooting)
- [What is tested](#what-is-tested)

## Quick start

```bash
flutter pub add accessibility_inspector
```

```dart
import 'package:accessibility_inspector/accessibility_inspector.dart';

MaterialApp(
  builder: (context, child) => A11yOverlay(child: child!),
  home: const HomePage(),
)
```

The overlay is on in debug builds only. Tap the badge for the summary.

## Recipes

### Fail a widget test

```dart
await tester.pumpWidget(const MyApp());
expectAccessible();
```

It throws on errors and warnings, and audits only what is on screen. Scroll and call it again for the rest. The package does not depend on `flutter_test`.

### Check larger text sizes

```dart
for (final scale in [1.0, 1.5, 2.0]) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
  expectAccessible();
}
tester.platformDispatcher.clearTextScaleFactorTestValue();
```

### Ignore one widget or one rule

```dart
A11yIgnore(rules: {A11yRule.contrastRatio}, child: slogan)

expectAccessible(auditor: const A11yAuditor(ignoredRules: {A11yRule.tapTargetSize}));
```

Leave `rules` out to skip the widget completely.

### Test the colours of a design system

```dart
expect(meetsWcagAA(colors.onSurface, colors.surface), isTrue);
expect(contrastRatio(colors.primary, colors.surface), greaterThanOrEqualTo(3));
```

The background colour must be opaque.

## What is checked

| Rule | Reports | Severity |
| --- | --- | --- |
| `tapTargetSize` | A control smaller than 48 x 48 | error |
| `missingSemanticsLabel` | A control a screen reader cannot name | error |
| `contrastRatio` | Text under 4.5:1, or 3:1 from 24 px (18.66 px bold) | error |
| `textScaleOverflow` | Text that is cut off. An ellipsis counts only when a larger text scale causes it | warning |

Limits:

- Contrast is reported only when the background is solid colour. Over a picture, gradient, blur, custom painter or another widget in a `Stack`, nothing is reported. This includes some Material parts, such as tab bar labels.
- Disabled controls are not checked for contrast. Icons, text fields and selectable text are not checked for contrast or cut off text.
- Hidden, scrolled away content and pages behind a route, dialog or drawer are skipped. Content covered in another way, such as by a persistent bottom sheet, is still checked.
- Material buttons and tiles are recognised from `package:flutter/material.dart`. Other controls are found by their `Semantics` or `GestureDetector`.
- It helps you find mistakes. It does not prove that an app meets WCAG. Test with a screen reader too.

## Troubleshooting

| Problem | Reason |
| --- | --- |
| Buttons are too small on desktop or web, but not on phones | Flutter shrinks them there. Set `materialTapTargetSize: MaterialTapTargetSize.padded` or lower `minTapTarget` |
| Faint text is not reported | Its background cannot be known. See the limits above |
| No overlay in a release build | That is the default. `enabled: true` turns it on |
| Boxes lag while scrolling | The overlay audits at most every 300 ms (`auditInterval`) |

## What is tested

- Label results against Flutter's `labeledTapTargetGuideline`.
- Stock Material widgets in light and dark themes give no reports.
- Hidden content, theme colours, the overlay and the demo screen.

Not tested yet: real Android and iOS devices, and screen readers.

## Contributing and license

Issues and pull requests are welcome. [MIT license](https://github.com/alisinaee/accessibility_inspector/blob/main/LICENSE).
