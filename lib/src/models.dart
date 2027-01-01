import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Severity level for an [A11yIssue].
enum A11ySeverity {
  /// Non-blocking accessibility issue or potential risk.
  warning,

  /// Accessibility violation that fails baseline standards.
  error,
}

/// Accessibility rule evaluated by `A11yAuditor` and helper assertions.
enum A11yRule {
  /// Interactive element is smaller than the minimum recommended tap target.
  tapTargetSize,

  /// Interactive element has no accessible semantics label, text, or tooltip.
  missingSemanticsLabel,

  /// Text contrast ratio against the background painted under it is below threshold.
  contrastRatio,

  /// Text overflows, truncates, or clips under the current layout/text scale.
  textScaleOverflow,
}

/// A single accessibility finding reported by an audit or assertion check.
class A11yIssue {
  /// Creates an immutable accessibility issue.
  const A11yIssue({
    required this.rule,
    required this.severity,
    required this.message,
    required this.bounds,
    required this.widgetType,
    required this.suggestedFix,
  });

  /// The rule that triggered this issue.
  final A11yRule rule;

  /// Whether this finding is a warning or an error.
  final A11ySeverity severity;

  /// Human-readable description of the violation.
  final String message;

  /// The visible part of the affected widget, in global logical pixels.
  final Rect bounds;

  /// Type name of the offending widget.
  final String widgetType;

  /// Actionable guidance for resolving the issue.
  final String suggestedFix;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is A11yIssue &&
        other.rule == rule &&
        other.severity == severity &&
        other.message == message &&
        other.bounds == bounds &&
        other.widgetType == widgetType &&
        other.suggestedFix == suggestedFix;
  }

  @override
  int get hashCode => Object.hash(rule, severity, message, bounds, widgetType, suggestedFix);

  @override
  String toString() {
    final loc = '(${bounds.left.toStringAsFixed(1)}, ${bounds.top.toStringAsFixed(1)}, '
        '${bounds.width.toStringAsFixed(1)}x${bounds.height.toStringAsFixed(1)})';
    return '[${severity.name.toUpperCase()}] ${rule.name} on $widgetType $loc: '
        '$message (Fix: $suggestedFix)';
  }
}

/// Aggregated result produced by `A11yAuditor.audit`.
class A11yAuditReport {
  /// Creates an immutable audit report from [issues].
  A11yAuditReport({required List<A11yIssue> issues})
      : issues = List<A11yIssue>.unmodifiable(issues);

  /// An empty report representing a clean audit pass.
  static final A11yAuditReport empty = A11yAuditReport(issues: const []);

  /// All findings detected during the audit.
  final List<A11yIssue> issues;

  /// Findings whose severity is [A11ySeverity.error].
  List<A11yIssue> get errors =>
      issues.where((issue) => issue.severity == A11ySeverity.error).toList(growable: false);

  /// Findings whose severity is [A11ySeverity.warning].
  List<A11yIssue> get warnings =>
      issues.where((issue) => issue.severity == A11ySeverity.warning).toList(growable: false);

  /// Whether the audit completed with zero [A11ySeverity.error] findings.
  bool get passed => errors.isEmpty;

  /// Returns all findings matching [rule].
  List<A11yIssue> issuesForRule(A11yRule rule) =>
      issues.where((issue) => issue.rule == rule).toList(growable: false);

  @override
  bool operator ==(Object other) => other is A11yAuditReport && listEquals(other.issues, issues);

  @override
  int get hashCode => Object.hashAll(issues);

  @override
  String toString() {
    if (issues.isEmpty) {
      return 'A11yAuditReport(passed: true, errors: 0, warnings: 0)';
    }
    final buffer = StringBuffer(
      'A11yAuditReport(passed: $passed, errors: ${errors.length}, '
      'warnings: ${warnings.length})',
    );
    for (final issue in issues) {
      buffer.writeln('\n  - $issue');
    }
    return buffer.toString();
  }
}
