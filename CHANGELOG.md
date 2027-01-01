# Changelog

All notable changes to this project will be documented in this file.

## 0.1.0

- Initial release of `accessibility_inspector`.
- Added WCAG 2.1 contrast utilities (`relativeLuminance`, `contrastRatio`, `meetsWcagAA`, `meetsWcagAAA`).
- Added core audit models (`A11ySeverity`, `A11yRule`, `A11yIssue`, `A11yAuditReport`).
- Added `A11yAuditor` for inspecting tap target sizes, missing semantics labels, explicit text contrast against detectable ancestor backgrounds, and text-scale overflow/truncation.
- Added `A11yOverlay` debug widget with color-coded bounding boxes and a toggleable HUD counter badge and summary panel.
- Added standalone assertion helpers (`checkMinTapTarget`, `checkContrast`, `checkHasSemanticsLabel`, `expectCleanA11yReport`) with zero dependency on `flutter_test`.
