import 'package:flutter/widgets.dart';

import 'auditor.dart';
import 'contrast.dart';
import 'models.dart';

/// Exception thrown by [expectCleanA11yReport] when an [A11yAuditReport] fails.
class A11yAuditFailure implements Exception {
  /// Creates an [A11yAuditFailure] wrapping [report].
  const A11yAuditFailure({
    required this.report,
    required this.allowWarnings,
    required this.message,
  });

  /// The failing audit report.
  final A11yAuditReport report;

  /// Whether warnings were permitted by the assertion call.
  final bool allowWarnings;

  /// Formatted failure summary including every violating issue.
  final String message;

  @override
  String toString() => 'A11yAuditFailure: $message';
}

/// Checks whether [size] meets [minTapTarget] on both width and height.
///
/// Returns an [A11yIssue] when undersized, or `null` if compliant.
A11yIssue? checkMinTapTarget(
  Size size, {
  double minTapTarget = 48.0,
  Rect bounds = Rect.zero,
  String widgetType = 'Widget',
  String? description,
}) {
  if (size.width >= minTapTarget && size.height >= minTapTarget) {
    return null;
  }
  final targetDesc = description != null ? ' ($description)' : '';
  return A11yIssue(
    rule: A11yRule.tapTargetSize,
    severity: A11ySeverity.error,
    message: 'Tap target$targetDesc is ${size.width.toStringAsFixed(1)}x'
        '${size.height.toStringAsFixed(1)} px; minimum is '
        '${minTapTarget.toStringAsFixed(1)}x${minTapTarget.toStringAsFixed(1)} px.',
    bounds: bounds == Rect.zero ? Offset.zero & size : bounds,
    widgetType: widgetType,
    suggestedFix: 'Increase padding or wrap in ConstrainedBox(constraints: '
        'BoxConstraints(minWidth: ${minTapTarget.toStringAsFixed(0)}, '
        'minHeight: ${minTapTarget.toStringAsFixed(0)})).',
  );
}

/// Checks whether [foreground] on [background] meets [minContrastRatio].
///
/// When [largeText] is `true`, a [minContrastRatio] of `4.5` (AA) becomes `3.0` and one of
/// `7.0` (AAA) becomes `4.5`. Other values are used as they are.
/// Returns an [A11yIssue] on failure, or `null` if compliant.
A11yIssue? checkContrast(
  Color foreground,
  Color background, {
  double minContrastRatio = wcagAANormalContrast,
  bool largeText = false,
  Rect bounds = Rect.zero,
  String widgetType = 'Text',
  String? description,
}) {
  var threshold = minContrastRatio;
  if (largeText && threshold == wcagAANormalContrast) threshold = wcagAALargeContrast;
  if (largeText && threshold == wcagAAANormalContrast) threshold = wcagAAALargeContrast;
  final ratio = contrastRatio(foreground, background);
  if (ratio >= threshold) {
    return null;
  }
  final targetDesc = description != null ? ' "$description"' : '';
  return A11yIssue(
    rule: A11yRule.contrastRatio,
    severity: A11ySeverity.error,
    message: 'Contrast ratio for$targetDesc is ${ratio.toStringAsFixed(2)}:1; '
        'minimum required is ${threshold.toStringAsFixed(1)}:1.',
    bounds: bounds,
    widgetType: widgetType,
    suggestedFix: 'Darken the foreground or lighten the background (or vice versa) '
        'until contrast reaches at least ${threshold.toStringAsFixed(1)}:1.',
  );
}

/// Checks whether an interactive widget has a non-empty semantics [label].
///
/// Returns an [A11yIssue] when [label] is `null` or whitespace-only, or `null`
/// if compliant.
A11yIssue? checkHasSemanticsLabel(
  String? label, {
  Rect bounds = Rect.zero,
  String widgetType = 'Widget',
  String? description,
}) {
  if (label != null && label.trim().isNotEmpty) {
    return null;
  }
  final targetDesc = description != null ? ' ($description)' : '';
  return A11yIssue(
    rule: A11yRule.missingSemanticsLabel,
    severity: A11ySeverity.error,
    message: 'Interactive element$targetDesc is missing a semantics label.',
    bounds: bounds,
    widgetType: widgetType,
    suggestedFix: 'Add a descriptive Semantics(label: ...), tooltip, or visible Text child.',
  );
}

/// Throws an [A11yAuditFailure] if [report] contains errors, or warnings when
/// [allowWarnings] is `false`.
void expectCleanA11yReport(
  A11yAuditReport report, {
  bool allowWarnings = false,
}) {
  final failing = allowWarnings ? report.errors : report.issues;
  if (failing.isEmpty) {
    return;
  }
  final buffer = StringBuffer(
    'Expected clean accessibility report, found ${failing.length} '
    '${failing.length == 1 ? 'issue' : 'issues'} '
    '(${report.errors.length} error(s), ${report.warnings.length} warning(s)):',
  );
  for (final issue in failing) {
    buffer.writeln('\n  - $issue');
  }
  throw A11yAuditFailure(
    report: report,
    allowWarnings: allowWarnings,
    message: buffer.toString(),
  );
}

/// Audits the screen and throws an [A11yAuditFailure] if anything is wrong.
///
/// The one line a widget test needs, after `pumpWidget`:
///
/// ```dart
/// expectAccessible();
/// ```
///
/// Without [context] the whole app is audited. [allowWarnings], [minTapTarget] and
/// [minContrastRatio] work as in [expectCleanA11yReport] and [A11yAuditor.audit].
void expectAccessible({
  BuildContext? context,
  A11yAuditor auditor = const A11yAuditor(),
  bool allowWarnings = false,
  double minTapTarget = 48.0,
  double minContrastRatio = wcagAANormalContrast,
}) {
  final root = context ?? WidgetsBinding.instance.rootElement;
  if (root == null) throw StateError('No widgets to audit. Call pumpWidget first.');
  expectCleanA11yReport(
    auditor.audit(root, minTapTarget: minTapTarget, minContrastRatio: minContrastRatio),
    allowWarnings: allowWarnings,
  );
}
