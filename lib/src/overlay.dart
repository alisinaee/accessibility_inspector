// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'auditor.dart';
import 'contrast.dart';
import 'models.dart';

/// A debug-friendly wrapper widget that audits [child] and highlights failing
/// accessibility nodes live with color-coded bounding boxes and a toggleable
/// HUD counter badge.
///
/// When [enabled] is `false`, [child] is returned directly with zero overhead.
class A11yOverlay extends StatefulWidget {
  /// Creates an [A11yOverlay] wrapping [child].
  const A11yOverlay({
    super.key,
    required this.child,
    this.enabled = true,
    this.minTapTarget = 48.0,
    this.minContrastRatio = wcagAANormalContrast,
    this.auditor = const A11yAuditor(),
    this.initiallyShowHighlights = true,
    this.badgeAlignment = Alignment.topRight,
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

  /// Optional callback invoked whenever a new [A11yAuditReport] is produced.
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
  bool _auditScheduled = false;

  @override
  void initState() {
    super.initState();
    _showHighlights = widget.initiallyShowHighlights;
    if (widget.enabled) {
      _scheduleAudit();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.enabled) {
      _scheduleAudit();
    }
  }

  @override
  void didUpdateWidget(covariant A11yOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _report = A11yAuditReport.empty;
      _boxes = const [];
      _showSummary = false;
      return;
    }

    if (!oldWidget.enabled ||
        oldWidget.minTapTarget != widget.minTapTarget ||
        oldWidget.minContrastRatio != widget.minContrastRatio ||
        oldWidget.auditor != widget.auditor ||
        oldWidget.child != widget.child) {
      _scheduleAudit();
    }
  }

  void _scheduleAudit() {
    if (_auditScheduled) {
      return;
    }
    _auditScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _auditScheduled = false;
      if (!mounted || !widget.enabled) {
        return;
      }
      _runAudit();
    });
  }

  void _runAudit() {
    final contentContext = _contentKey.currentContext;
    if (contentContext == null || !contentContext.mounted) {
      return;
    }

    final report = widget.auditor.audit(
      contentContext,
      minTapTarget: widget.minTapTarget,
      minContrastRatio: widget.minContrastRatio,
    );

    final overlayRenderObject = _overlayKey.currentContext?.findRenderObject();
    final overlayBox =
        overlayRenderObject is RenderBox && overlayRenderObject.hasSize
            ? overlayRenderObject
            : null;

    final boxes = report.issues.map((issue) {
      final localRect = overlayBox != null
          ? Rect.fromPoints(
              overlayBox.globalToLocal(issue.bounds.topLeft),
              overlayBox.globalToLocal(issue.bounds.bottomRight),
            )
          : issue.bounds;
      return _OverlayIssueBox(issue: issue, localBounds: localRect);
    }).toList(growable: false);

    setState(() {
      _report = report;
      _boxes = boxes;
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
    if (!widget.enabled) {
      return widget.child;
    }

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
          KeyedSubtree(
            key: _contentKey,
            child: widget.child,
          ),
          if (_showHighlights && _boxes.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _A11yOverlayPainter(boxes: _boxes),
                ),
              ),
            ),
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: widget.badgeAlignment,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _HudBadge(
                        issueCount: issueCount,
                        backgroundColor: badgeColor,
                        expanded: _showSummary,
                        onTap: _toggleHud,
                      ),
                      if (_showSummary) ...[
                        const SizedBox(height: 8),
                        _SummaryPanel(
                          report: _report,
                          showHighlights: _showHighlights,
                          onToggleHighlights: _toggleHighlights,
                          onRescan: _runAudit,
                        ),
                      ],
                    ],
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
    final labelCount =
        report.issuesForRule(A11yRule.missingSemanticsLabel).length;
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
    final badgeColor =
        count == 0 ? const Color(0xFF81C784) : const Color(0xFFFF8A80);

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
    for (final entry in boxes) {
      final isError = entry.issue.severity == A11ySeverity.error;
      final strokeColor =
          isError ? const Color(0xFFE53935) : const Color(0xFFFB8C00);
      final fillPaint = Paint()
        ..color = strokeColor.withAlpha(34)
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final rect = entry.localBounds;
      canvas.drawRect(rect, fillPaint);
      canvas.drawRect(rect, borderPaint);

      final shortLabel = _shortRuleLabel(entry.issue.rule);
      final textPainter = TextPainter(
        text: TextSpan(
          text: shortLabel,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final pillWidth = textPainter.width + 6;
      final pillHeight = textPainter.height + 2;
      final pillTop =
          (rect.top - pillHeight) >= 0 ? rect.top - pillHeight : rect.top;
      final pillRect = Rect.fromLTWH(rect.left, pillTop, pillWidth, pillHeight);
      canvas.drawRect(pillRect, Paint()..color = strokeColor);
      textPainter.paint(canvas, Offset(pillRect.left + 3, pillRect.top + 1));
      textPainter.dispose();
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
