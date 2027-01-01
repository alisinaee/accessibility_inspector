// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'assertions.dart';
import 'contrast.dart';
import 'models.dart';

/// Scans a widget subtree for common Flutter accessibility violations.
///
/// Checks rendered descendants of the provided [BuildContext] for:
/// - Undersized interactive tap targets (`< minTapTarget` on width or height)
/// - Interactive widgets lacking a semantics label, text, or tooltip
/// - `Text` widgets with an explicit foreground color failing WCAG contrast
///   against a detectable ancestor `ColoredBox`, `DecoratedBox`, or `Material`
/// - `Text` widgets that truncate or clip under the active layout/text scale
class A11yAuditor {
  /// Creates a reusable accessibility auditor.
  const A11yAuditor();

  /// Runs an accessibility audit over the rendered subtree rooted at [context].
  A11yAuditReport audit(
    BuildContext context, {
    double minTapTarget = 48.0,
    double minContrastRatio = wcagAANormalContrast,
  }) {
    final issues = <A11yIssue>[];
    final rootElement = context is Element ? context : null;
    if (rootElement == null || !rootElement.mounted) {
      return A11yAuditReport.empty;
    }

    final state = _AuditState(
      minTapTarget: minTapTarget,
      minContrastRatio: minContrastRatio,
      issues: issues,
    );

    _visitElement(rootElement, const _AncestorContext(), state);
    return A11yAuditReport(issues: issues);
  }

  void _visitElement(
    Element element,
    _AncestorContext ancestor,
    _AuditState state,
  ) {
    final widget = element.widget;

    if (widget is Offstage && widget.offstage) {
      return;
    }
    if (widget is Visibility && !widget.visible) {
      return;
    }

    final nextBackground = _extractBackgroundColor(widget);
    final backgrounds = nextBackground != null
        ? [...ancestor.backgrounds, nextBackground]
        : ancestor.backgrounds;

    final hasSemanticsLabel =
        ancestor.hasSemanticsLabel || _widgetProvidesOwnSemanticsLabel(widget);
    final hasTooltip = ancestor.hasTooltip || _widgetProvidesTooltip(widget);
    var insideInteractive = ancestor.insideInteractive;

    final isSemanticsInteractive = widget is Semantics &&
        (widget.properties.button == true ||
            widget.properties.link == true ||
            widget.properties.onTap != null ||
            widget.properties.onLongPress != null);

    if (!insideInteractive) {
      final interactiveInfo = _inspectInteractiveWidget(
        element,
        widget,
        hasAncestorLabel: ancestor.hasSemanticsLabel,
        hasAncestorTooltip: ancestor.hasTooltip,
      );

      if (interactiveInfo != null) {
        final bounds = _globalBoundsOf(element);
        if (bounds != null && !bounds.isEmpty) {
          final tapIssue = checkMinTapTarget(
            bounds.size,
            minTapTarget: state.minTapTarget,
            bounds: bounds,
            widgetType: interactiveInfo.widgetType,
          );
          if (tapIssue != null) {
            state.issues.add(tapIssue);
          }

          if (!interactiveInfo.hasLabel) {
            final labelIssue = checkHasSemanticsLabel(
              null,
              bounds: bounds,
              widgetType: interactiveInfo.widgetType,
            );
            if (labelIssue != null) {
              state.issues.add(labelIssue);
            }
          }
        }

        if (interactiveInfo.suppressDescendantInteractive ||
            isSemanticsInteractive) {
          insideInteractive = true;
        }
      }
    }

    if (widget is Text) {
      _auditTextWidget(element, widget, backgrounds, state);
    }

    final childContext = _AncestorContext(
      backgrounds: backgrounds,
      hasSemanticsLabel: hasSemanticsLabel,
      hasTooltip: hasTooltip,
      insideInteractive: insideInteractive,
    );

    element.visitChildren((child) {
      _visitElement(child, childContext, state);
    });
  }

  void _auditTextWidget(
    Element element,
    Text widget,
    List<Color> backgrounds,
    _AuditState state,
  ) {
    final textContent = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (textContent.trim().isEmpty) {
      return;
    }

    final bounds = _globalBoundsOf(element);
    if (bounds == null || bounds.isEmpty) {
      return;
    }

    final explicitColor = widget.style?.color ?? widget.textSpan?.style?.color;
    final resolvedBackground = _compositeBackground(backgrounds);
    final effectiveStyle = DefaultTextStyle.of(element).style.merge(
          widget.style,
        );

    if (explicitColor != null && resolvedBackground != null) {
      final largeText = isLargeWcagText(
        fontSize: effectiveStyle.fontSize,
        fontWeight: effectiveStyle.fontWeight,
      );
      final issue = checkContrast(
        explicitColor,
        resolvedBackground,
        minContrastRatio: state.minContrastRatio,
        largeText: largeText,
        bounds: bounds,
        widgetType: 'Text',
        description: _truncate(textContent, 32),
      );
      if (issue != null) {
        state.issues.add(issue);
      }
    }

    final paragraph = _findDescendantRenderParagraph(element);
    if (paragraph != null && paragraph.hasSize) {
      final didTruncate = paragraph.didExceedMaxLines;
      final didClipVertically = _didParagraphClipVertically(
        element,
        paragraph,
        textContent,
        effectiveStyle,
      );

      if (didTruncate || didClipVertically) {
        final reason = didTruncate
            ? 'exceeds maxLines and may truncate'
            : 'clips vertically inside its fixed-height container';
        state.issues.add(
          A11yIssue(
            rule: A11yRule.textScaleOverflow,
            severity: A11ySeverity.warning,
            message:
                'Text "${_truncate(textContent, 32)}" $reason at the current '
                'text scale.',
            bounds: bounds,
            widgetType: 'Text',
            suggestedFix:
                'Allow flexible height/wrapping, avoid tight maxLines, or '
                'test with MediaQuery textScaler up to 2.0x.',
          ),
        );
      }
    }
  }

  bool _didParagraphClipVertically(
    Element element,
    RenderParagraph paragraph,
    String textContent,
    TextStyle effectiveStyle,
  ) {
    final constraints = paragraph.constraints;
    if (!constraints.hasTightHeight || !paragraph.size.width.isFinite) {
      return false;
    }
    final painter = TextPainter(
      text: TextSpan(text: textContent, style: effectiveStyle),
      textDirection: Directionality.maybeOf(element) ?? TextDirection.ltr,
      textScaler: MediaQuery.maybeTextScalerOf(element) ?? TextScaler.noScaling,
      maxLines: paragraph.maxLines,
    )..layout(maxWidth: paragraph.size.width);

    final overflowed = painter.height > paragraph.size.height + 1.0;
    painter.dispose();
    return overflowed;
  }

  _InteractiveInfo? _inspectInteractiveWidget(
    Element element,
    Widget widget, {
    required bool hasAncestorLabel,
    required bool hasAncestorTooltip,
  }) {
    if (widget is IconButton) {
      if (widget.onPressed == null && widget.onLongPress == null) {
        return null;
      }
      final hasOwnLabel = _isNonEmpty(widget.tooltip) ||
          hasAncestorLabel ||
          hasAncestorTooltip ||
          _subtreeHasAccessibleLabel(element);
      return _InteractiveInfo(
        widgetType: 'IconButton',
        hasLabel: hasOwnLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is FloatingActionButton) {
      if (widget.onPressed == null) {
        return null;
      }
      final hasOwnLabel = _isNonEmpty(widget.tooltip) ||
          hasAncestorLabel ||
          hasAncestorTooltip ||
          _subtreeHasAccessibleLabel(element);
      return _InteractiveInfo(
        widgetType: 'FloatingActionButton',
        hasLabel: hasOwnLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is ElevatedButton ||
        widget is TextButton ||
        widget is OutlinedButton ||
        widget is FilledButton) {
      final isEnabled = switch (widget) {
        final ElevatedButton b => b.enabled,
        final TextButton b => b.enabled,
        final OutlinedButton b => b.enabled,
        final FilledButton b => b.enabled,
        _ => false,
      };
      if (!isEnabled) {
        return null;
      }
      final hasOwnLabel = hasAncestorLabel ||
          hasAncestorTooltip ||
          _subtreeHasAccessibleLabel(element);
      return _InteractiveInfo(
        widgetType: widget.runtimeType.toString(),
        hasLabel: hasOwnLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is ListTile) {
      if (!widget.enabled ||
          (widget.onTap == null && widget.onLongPress == null)) {
        return null;
      }
      final hasOwnLabel = hasAncestorLabel ||
          hasAncestorTooltip ||
          _subtreeHasAccessibleLabel(element);
      return _InteractiveInfo(
        widgetType: 'ListTile',
        hasLabel: hasOwnLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is PopupMenuButton) {
      if (!widget.enabled) {
        return null;
      }
      final hasOwnLabel = _isNonEmpty(widget.tooltip) ||
          hasAncestorLabel ||
          hasAncestorTooltip ||
          _subtreeHasAccessibleLabel(element);
      return _InteractiveInfo(
        widgetType: 'PopupMenuButton',
        hasLabel: hasOwnLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is Switch) {
      if (widget.onChanged == null) {
        return null;
      }
      return _InteractiveInfo(
        widgetType: 'Switch',
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    if (widget is Checkbox) {
      if (widget.onChanged == null) {
        return null;
      }
      return _InteractiveInfo(
        widgetType: 'Checkbox',
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    if (widget is Radio) {
      // Retained for compatibility with Flutter >=3.24.0 where RadioGroup
      // is not yet available.
      if (widget.onChanged == null) {
        return null;
      }
      return _InteractiveInfo(
        widgetType: 'Radio',
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    if (widget is Slider) {
      if (widget.onChanged == null) {
        return null;
      }
      return _InteractiveInfo(
        widgetType: 'Slider',
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _isNonEmpty(widget.label) ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    if (widget is Semantics) {
      final props = widget.properties;
      final isInteractive = props.button == true ||
          props.link == true ||
          props.onTap != null ||
          props.onLongPress != null;
      if (!isInteractive) {
        return null;
      }
      final hasOwnPropsLabel = _isNonEmpty(props.label) ||
          _isNonEmpty(props.value) ||
          _isNonEmpty(props.hint);
      final hasLabel = hasOwnPropsLabel ||
          hasAncestorLabel ||
          hasAncestorTooltip ||
          (!widget.excludeSemantics && _subtreeHasAccessibleLabel(element));
      return _InteractiveInfo(
        widgetType: 'Semantics',
        hasLabel: hasLabel,
        suppressDescendantInteractive: true,
      );
    }

    if (widget is InkResponse) {
      final isInteractive = widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null ||
          widget.onTapDown != null ||
          widget.onSecondaryTap != null;
      if (!isInteractive) {
        return null;
      }
      final typeName = widget is InkWell ? 'InkWell' : 'InkResponse';
      return _InteractiveInfo(
        widgetType: typeName,
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    if (widget is GestureDetector) {
      final isInteractive = widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null ||
          widget.onTapUp != null ||
          widget.onTapDown != null ||
          widget.onSecondaryTap != null;
      if (!isInteractive) {
        return null;
      }
      return _InteractiveInfo(
        widgetType: 'GestureDetector',
        hasLabel: hasAncestorLabel ||
            hasAncestorTooltip ||
            _subtreeHasAccessibleLabel(element),
        suppressDescendantInteractive: true,
      );
    }

    return null;
  }

  bool _widgetProvidesOwnSemanticsLabel(Widget widget) {
    if (widget is Semantics) {
      final props = widget.properties;
      return _isNonEmpty(props.label) ||
          _isNonEmpty(props.value) ||
          _isNonEmpty(props.hint);
    }
    return false;
  }

  bool _widgetProvidesTooltip(Widget widget) {
    if (widget is Tooltip) {
      return _isNonEmpty(widget.message) ||
          (widget.richMessage != null &&
              _isNonEmpty(widget.richMessage!.toPlainText()));
    }
    return false;
  }

  bool _subtreeHasAccessibleLabel(Element root) {
    var found = false;

    void walk(Element element) {
      if (found) {
        return;
      }
      final widget = element.widget;

      if (widget is Offstage && widget.offstage) {
        return;
      }
      if (widget is Visibility && !widget.visible) {
        return;
      }
      if (widget is ExcludeSemantics && widget.excluding) {
        return;
      }

      if (widget is Semantics) {
        final props = widget.properties;
        if (_isNonEmpty(props.label) ||
            _isNonEmpty(props.value) ||
            _isNonEmpty(props.hint)) {
          found = true;
          return;
        }
        if (widget.excludeSemantics) {
          return;
        }
      }

      if (widget is Tooltip) {
        if (_isNonEmpty(widget.message) ||
            (widget.richMessage != null &&
                _isNonEmpty(widget.richMessage!.toPlainText()))) {
          found = true;
          return;
        }
      }

      if (widget is Text) {
        final text = widget.data ?? widget.textSpan?.toPlainText();
        if (_isNonEmpty(widget.semanticsLabel) || _isNonEmpty(text)) {
          found = true;
          return;
        }
      }

      if (widget is RichText) {
        if (_isNonEmpty(widget.text.toPlainText())) {
          found = true;
          return;
        }
      }

      if (widget is Icon && _isNonEmpty(widget.semanticLabel)) {
        found = true;
        return;
      }

      if (widget is Image && _isNonEmpty(widget.semanticLabel)) {
        found = true;
        return;
      }

      if (widget is IconButton && _isNonEmpty(widget.tooltip)) {
        found = true;
        return;
      }

      element.visitChildren(walk);
    }

    root.visitChildren(walk);
    return found;
  }

  Color? _extractBackgroundColor(Widget widget) {
    if (widget is ColoredBox && !isFullyTransparentColor(widget.color)) {
      return widget.color;
    }
    if (widget is DecoratedBox) {
      final decoration = widget.decoration;
      if (decoration is BoxDecoration &&
          decoration.color != null &&
          !isFullyTransparentColor(decoration.color!)) {
        return decoration.color;
      }
    }
    if (widget is Material &&
        widget.type != MaterialType.transparency &&
        widget.color != null &&
        !isFullyTransparentColor(widget.color!)) {
      return widget.color;
    }
    return null;
  }

  Color? _compositeBackground(List<Color> backgrounds) {
    if (backgrounds.isEmpty) {
      return null;
    }
    Color? base;
    for (final color in backgrounds) {
      if (isOpaqueColor(color)) {
        base = color;
      } else if (base != null) {
        base = Color.alphaBlend(color, base);
      } else {
        base = color;
      }
    }
    return base;
  }

  RenderParagraph? _findDescendantRenderParagraph(Element element) {
    final renderObject = element.renderObject;
    if (renderObject is RenderParagraph) {
      return renderObject;
    }
    RenderParagraph? found;
    element.visitChildren((child) {
      if (found != null) {
        return;
      }
      found = _findDescendantRenderParagraph(child);
    });
    return found;
  }

  Rect? _globalBoundsOf(Element element) {
    final renderObject = element.renderObject;
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    final topLeft = renderObject.localToGlobal(Offset.zero);
    return topLeft & renderObject.size;
  }

  bool _isNonEmpty(String? value) => value != null && value.trim().isNotEmpty;

  String _truncate(String value, int maxLength) {
    final normalized = value.replaceAll('\n', ' ').trim();
    if (normalized.length <= maxLength) {
      return normalized;
    }
    return '${normalized.substring(0, maxLength - 3)}...';
  }
}

class _AncestorContext {
  const _AncestorContext({
    this.backgrounds = const [],
    this.hasSemanticsLabel = false,
    this.hasTooltip = false,
    this.insideInteractive = false,
  });

  final List<Color> backgrounds;
  final bool hasSemanticsLabel;
  final bool hasTooltip;
  final bool insideInteractive;
}

class _AuditState {
  _AuditState({
    required this.minTapTarget,
    required this.minContrastRatio,
    required this.issues,
  });

  final double minTapTarget;
  final double minContrastRatio;
  final List<A11yIssue> issues;
}

class _InteractiveInfo {
  const _InteractiveInfo({
    required this.widgetType,
    required this.hasLabel,
    required this.suppressDescendantInteractive,
  });

  final String widgetType;
  final bool hasLabel;
  final bool suppressDescendantInteractive;
}
