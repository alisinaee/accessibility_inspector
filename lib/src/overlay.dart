// New Flutter versions deprecate package:flutter/material.dart, Flutter 3.27 needs it.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'auditor.dart';
import 'contrast.dart';
import 'ignore.dart';
import 'models.dart';

/// Draws a box around every accessibility problem on screen, with a counter badge that opens a
/// summary.
///
/// It audits again after frames are drawn, at most every [auditInterval], so it follows scrolling,
/// new routes and changing state. While the app draws nothing, it does no work.
///
/// When [enabled] is `false` only [child] is built and nothing is audited. [enabled] is
/// [kDebugMode] unless you say otherwise, so release builds never show it by accident.
///
/// Put it around `MaterialApp`, or in `MaterialApp.builder`.
class A11yOverlay extends StatefulWidget {
  /// Creates an [A11yOverlay] wrapping [child].
  const A11yOverlay({
    super.key,
    required this.child,
    this.enabled = kDebugMode,
    this.minTapTarget = 48.0,
    this.minContrastRatio = wcagAANormalContrast,
    this.auditor = const A11yAuditor(),
    this.initiallyShowHighlights = true,
    this.badgeAlignment = Alignment.topRight,
    this.auditInterval = const Duration(milliseconds: 300),
    this.onReport,
  });

  /// The widget subtree to inspect.
  final Widget child;

  /// Whether auditing and overlay rendering are active.
  final bool enabled;

  /// Minimum interactive tap target dimension in logical pixels.
  final double minTapTarget;

  /// Minimum contrast ratio required for normal text.
  final double minContrastRatio;

  /// Auditor implementation used to scan [child].
  final A11yAuditor auditor;

  /// Initial visibility of bounding-box highlights when [enabled] is `true`.
  final bool initiallyShowHighlights;

  /// Alignment of the floating HUD counter badge inside the overlay.
  final AlignmentGeometry badgeAlignment;

  /// The shortest time between two audits.
  final Duration auditInterval;

  /// Called with the first report, and then each time the report changes.
  final ValueChanged<A11yAuditReport>? onReport;

  @override
  State<A11yOverlay> createState() => _A11yOverlayState();
}

class _A11yOverlayState extends State<A11yOverlay> {
  final GlobalKey _overlayKey = GlobalKey();
  final GlobalKey _contentKey = GlobalKey();

  A11yAuditReport _report = A11yAuditReport.empty;
  List<_OverlayIssueBox> _boxes = const [];
  late bool _showHighlights;
  bool _showSummary = false;
  bool _watching = false;
  bool _reported = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _showHighlights = widget.initiallyShowHighlights;
    if (widget.enabled) _start();
  }

  @override
  void didUpdateWidget(covariant A11yOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _timer?.cancel();
      _timer = null;
      _report = A11yAuditReport.empty;
      _boxes = const [];
      _reported = false;
      _showSummary = false;
    } else if (!oldWidget.enabled) {
      _start();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Audits after the next frame, and again some time after every later frame.
  void _start() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _runAudit();
    });
    if (!_watching) _watch();
  }

  // A post-frame callback asks for no frame, so this costs nothing while the app is still.
  void _watch() {
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      if (!mounted || !widget.enabled) return;
      _timer ??= Timer(widget.auditInterval, () {
        _timer = null;
        if (mounted && widget.enabled) _runAudit();
      });
      _watch();
    });
  }

  void _runAudit() {
    final contentContext = _contentKey.currentContext;
    final overlayBox = _overlayKey.currentContext?.findRenderObject();
    if (contentContext == null || overlayBox is! RenderBox || !overlayBox.hasSize) return;

    final A11yAuditReport report;
    try {
      report = widget.auditor.audit(
        contentContext,
        minTapTarget: widget.minTapTarget,
        minContrastRatio: widget.minContrastRatio,
      );
    } catch (error, stack) {
      // The inspector must never break the app it inspects.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'accessibility_inspector'),
      );
      return;
    }

    if (_reported && report == _report) return;
    _reported = true;
    setState(() {
      _report = report;
      _boxes = [
        for (final issue in report.issues)
          _OverlayIssueBox(
            issue: issue,
            localBounds: Rect.fromPoints(
              overlayBox.globalToLocal(issue.bounds.topLeft),
              overlayBox.globalToLocal(issue.bounds.bottomRight),
            ),
          ),
      ];
    });
    widget.onReport?.call(report);
  }

  void _toggleHud() {
    setState(() {
      _showSummary = !_showSummary;
      _showHighlights = _showSummary || _showHighlights;
    });
  }

  void _toggleHighlights() {
    setState(() {
      _showHighlights = !_showHighlights;
    });
  }

  @override
  Widget build(BuildContext context) {
    // The key keeps the state of the app when the overlay is turned on or off.
    final content = KeyedSubtree(key: _contentKey, child: widget.child);
    if (!widget.enabled) return content;

    final issueCount = _report.issues.length;
    final hasErrors = _report.errors.isNotEmpty;
    final badgeColor = issueCount == 0
        ? const Color(0xFF1B5E20)
        : hasErrors
            ? const Color(0xFFC62828)
            : const Color(0xFFE65100);

    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;

    return Directionality(
      textDirection: textDirection,
      child: Stack(
        key: _overlayKey,
        fit: StackFit.passthrough,
        children: [
          content,
          if (_showHighlights && _boxes.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _A11yOverlayPainter(boxes: _boxes),
                ),
              ),
            ),
          Positioned.fill(
            // The inspector's own controls are not part of the app.
            child: A11yIgnore(
              child: _OwnStyle(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Align(
                      alignment: widget.badgeAlignment,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        // The panel opens towards the middle of the screen.
                        verticalDirection: widget.badgeAlignment.resolve(textDirection).y > 0
                            ? VerticalDirection.up
                            : VerticalDirection.down,
                        children: [
                          _HudBadge(
                            issueCount: issueCount,
                            backgroundColor: badgeColor,
                            expanded: _showSummary,
                            onTap: _toggleHud,
                          ),
                          if (_showSummary) ...[
                            const SizedBox(height: 8),
                            Flexible(
                              child: SingleChildScrollView(
                                child: _SummaryPanel(
                                  report: _report,
                                  showHighlights: _showHighlights,
                                  onToggleHighlights: _toggleHighlights,
                                  onRescan: _runAudit,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `MaterialApp.builder` sits under an error text style with a yellow underline, and a large text
/// scale would push the panel off small screens.
class _OwnStyle extends StatelessWidget {
  const _OwnStyle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: const TextStyle(decoration: TextDecoration.none),
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child),
    );
  }
}

class _HudBadge extends StatelessWidget {
  const _HudBadge({
    required this.issueCount,
    required this.backgroundColor,
    required this.expanded,
    required this.onTap,
  });

  final int issueCount;
  final Color backgroundColor;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = issueCount == 0
        ? 'Accessibility inspector: no issues found'
        : 'Accessibility inspector: $issueCount '
            '${issueCount == 1 ? 'issue' : 'issues'} found';

    return Semantics(
      button: true,
      toggled: expanded,
      label: label,
      child: GestureDetector(
        key: const ValueKey('a11y_overlay_badge'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.accessibility_new,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$issueCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({
    required this.report,
    required this.showHighlights,
    required this.onToggleHighlights,
    required this.onRescan,
  });

  final A11yAuditReport report;
  final bool showHighlights;
  final VoidCallback onToggleHighlights;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final tapCount = report.issuesForRule(A11yRule.tapTargetSize).length;
    final labelCount = report.issuesForRule(A11yRule.missingSemanticsLabel).length;
    final contrastCount = report.issuesForRule(A11yRule.contrastRatio).length;
    final scaleCount = report.issuesForRule(A11yRule.textScaleOverflow).length;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: DecoratedBox(
        key: const ValueKey('a11y_overlay_summary'),
        decoration: BoxDecoration(
          color: const Color(0xEE18181B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF3F3F46)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                report.passed ? 'A11y Audit: Passed' : 'A11y Audit: Issues',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _RuleRow(label: 'Tap targets', count: tapCount),
              _RuleRow(label: 'Semantics labels', count: labelCount),
              _RuleRow(label: 'Contrast ratio', count: contrastCount),
              _RuleRow(label: 'Text scale', count: scaleCount),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _PanelButton(
                    key: const ValueKey('a11y_overlay_toggle_highlights'),
                    label: showHighlights ? 'Hide boxes' : 'Show boxes',
                    onTap: onToggleHighlights,
                  ),
                  const SizedBox(width: 8),
                  _PanelButton(
                    key: const ValueKey('a11y_overlay_rescan'),
                    label: 'Re-scan',
                    onTap: onRescan,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final badgeColor = count == 0 ? const Color(0xFF81C784) : const Color(0xFFFF8A80);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFFE4E4E7), fontSize: 12),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: badgeColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF27272A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF52525B)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayIssueBox {
  const _OverlayIssueBox({required this.issue, required this.localBounds});

  final A11yIssue issue;
  final Rect localBounds;
}

class _A11yOverlayPainter extends CustomPainter {
  const _A11yOverlayPainter({required this.boxes});

  final List<_OverlayIssueBox> boxes;

  @override
  void paint(Canvas canvas, Size size) {
    // Problems on one box share a tag, so that they do not hide each other.
    final tags = <Rect, List<A11yIssue>>{};
    for (final entry in boxes) {
      tags.putIfAbsent(entry.localBounds, () => []).add(entry.issue);
    }

    Color colorOf(List<A11yIssue> issues) =>
        issues.any((issue) => issue.severity == A11ySeverity.error)
            ? const Color(0xFFD32F2F)
            : const Color(0xFFBF5300);

    // All boxes first, so that no box covers the tag of another one.
    for (final MapEntry(key: rect, value: issues) in tags.entries) {
      final color = colorOf(issues);
      canvas.drawRect(rect, Paint()..color = color.withAlpha(34));
      canvas.drawRect(
        rect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    for (final MapEntry(key: rect, value: issues) in tags.entries) {
      final text = TextPainter(
        text: TextSpan(
          text: issues.map((issue) => _shortRuleLabel(issue.rule)).join(' · '),
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final width = text.width + 6;
      final height = text.height + 2;
      final top = rect.top >= height ? rect.top - height : rect.top;
      final left = math.max(0.0, math.min(rect.left, size.width - width));
      canvas.drawRect(Rect.fromLTWH(left, top, width, height), Paint()..color = colorOf(issues));
      text.paint(canvas, Offset(left + 3, top + 1));
      text.dispose();
    }
  }

  String _shortRuleLabel(A11yRule rule) => switch (rule) {
        A11yRule.tapTargetSize => 'TAP',
        A11yRule.missingSemanticsLabel => 'LABEL',
        A11yRule.contrastRatio => 'CONTRAST',
        A11yRule.textScaleOverflow => 'SCALE',
      };

  @override
  bool shouldRepaint(covariant _A11yOverlayPainter oldDelegate) {
    return oldDelegate.boxes != boxes;
  }
}
