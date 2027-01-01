// New Flutter versions deprecate package:flutter/material.dart, Flutter 3.27 needs it.
// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'assertions.dart';
import 'background.dart';
import 'contrast.dart';
import 'geometry.dart';
import 'ignore.dart';
import 'models.dart';

/// Looks for common accessibility problems in what is on screen.
///
/// Rules:
/// - controls smaller than the minimum tap target,
/// - controls that a screen reader cannot name,
/// - text with too little contrast against a solid background,
/// - text that is cut off, or that is cut off only because of the text scale.
///
/// Only what can be seen is checked. Content that is hidden, transparent, scrolled out of view or
/// behind a route, dialog or drawer is skipped.
class A11yAuditor {
  /// Creates an auditor that skips [ignoredRules].
  const A11yAuditor({this.ignoredRules = const {}});

  /// Rules that are never reported.
  final Set<A11yRule> ignoredRules;

  /// Audits the widgets below and including [context].
  ///
  /// Call it after a frame, not during build. [minContrastRatio] is for normal text. Large text
  /// needs 3.0 when it is 4.5 (AA), and 4.5 when it is 7.0 (AAA).
  A11yAuditReport audit(
    BuildContext context, {
    double minTapTarget = 48.0,
    double minContrastRatio = wcagAANormalContrast,
  }) {
    if (context is! Element || !context.mounted) return A11yAuditReport.empty;
    final walk = _Walk(minTapTarget, minContrastRatio)..findBarriers(context);
    walk.visit(context, _Scope(ignored: ignoredRules));
    return A11yAuditReport(issues: walk.issues);
  }
}

/// What the ancestors of an element say about it.
class _Scope {
  const _Scope({
    this.ignored = const {},
    this.named = false,
    this.merged = false,
    this.disabled = false,
    this.unreachable = false,
    this.excluded = false,
    this.inTextField = false,
    this.inIcon = false,
    this.inText = false,
    this.owner,
  });

  final Set<A11yRule> ignored;

  /// A label or tooltip above applies to the control below.
  final bool named;

  /// A `MergeSemantics` above has a label somewhere inside it.
  final bool merged;

  /// Inside a disabled control, whose text WCAG does not require to have contrast.
  final bool disabled;

  /// Inside `IgnorePointer` or `AbsorbPointer`.
  final bool unreachable;

  /// Inside `ExcludeSemantics`.
  final bool excluded;

  final bool inTextField;
  final bool inIcon;
  final bool inText;

  /// Bounds of the gesture control around this element.
  final Rect? owner;

  _Scope copyWith({
    Set<A11yRule>? ignored,
    bool? named,
    bool? merged,
    bool? disabled,
    bool? unreachable,
    bool? excluded,
    bool? inTextField,
    bool? inIcon,
    bool? inText,
    Rect? owner,
  }) {
    return _Scope(
      ignored: ignored ?? this.ignored,
      named: named ?? this.named,
      merged: merged ?? this.merged,
      disabled: disabled ?? this.disabled,
      unreachable: unreachable ?? this.unreachable,
      excluded: excluded ?? this.excluded,
      inTextField: inTextField ?? this.inTextField,
      inIcon: inIcon ?? this.inIcon,
      inText: inText ?? this.inText,
      owner: owner ?? this.owner,
    );
  }
}

/// An element that the user can act on.
class _Control {
  const _Control(this.type, {this.gesture = false, this.ownNode = false, this.label});

  final String type;

  /// A gesture widget that may hold other controls. Framework controls such as buttons do not.
  final bool gesture;

  /// A button that is a semantics node of its own, so a label above it does not name it.
  final bool ownNode;

  /// A name the widget gives itself, such as a tooltip.
  final String? label;
}

class _Walk {
  _Walk(this.minTapTarget, this.minContrastRatio);

  final double minTapTarget;
  final double minContrastRatio;
  final List<A11yIssue> issues = [];

  /// For each element above a modal barrier, where that barrier is.
  final Map<Element, Rect> _barriers = {};

  /// A route, dialog, sheet or drawer puts a `BlockSemantics` over what it covers.
  void findBarriers(Element root) {
    final path = <Element>[];
    void walk(Element element) {
      final widget = element.widget;
      path.add(element);
      if (widget is BlockSemantics && widget.blocking) {
        final rect = globalRectOf(element);
        if (rect != null) {
          for (final above in path) {
            _barriers[above] = rect;
          }
        }
      }
      element.visitChildren(walk);
      path.removeLast();
    }

    walk(root);
  }

  void visit(Element element, _Scope scope) {
    final widget = element.widget;
    final renderObject = element is RenderObjectElement ? element.renderObject : null;

    if (_isHidden(element)) return;

    var next = scope;
    if (widget is A11yIgnore) {
      final rules = widget.rules;
      if (rules == null) return;
      next = next.copyWith(ignored: {...next.ignored, ...rules});
    }
    if (widget is Semantics) {
      if (widget.properties.enabled == false) next = next.copyWith(disabled: true);
      if (_nameOf(widget) != null) next = next.copyWith(named: true);
    }
    if (widget is Tooltip && _tooltipOf(widget) != null) next = next.copyWith(named: true);
    if (widget is MergeSemantics && _hasName(element, null)) next = next.copyWith(merged: true);
    if ((widget is IgnorePointer && widget.ignoring) ||
        (widget is AbsorbPointer && widget.absorbing)) {
      next = next.copyWith(unreachable: true);
    }
    if (widget is ExcludeSemantics && widget.excluding) next = next.copyWith(excluded: true);
    if (widget is TextField) {
      next = next.copyWith(inTextField: true, disabled: widget.enabled == false ? true : null);
    }
    // Text that can be selected or edited has gesture handlers of its own.
    if (widget is SelectableText || widget is EditableText) {
      next = next.copyWith(inTextField: true);
    }
    if (widget is Icon || widget is ImageIcon) next = next.copyWith(inIcon: true);
    if (widget is Text) next = next.copyWith(inText: true);

    final control = next.unreachable ? null : _controlOf(widget, next);
    var children = next;
    if (control != null) {
      final rect = globalRectOf(element);
      // The layers of one control (InkWell, Semantics, GestureDetector) share its bounds.
      final sameControl = control.gesture && rect != null && _same(rect, next.owner);
      if (!sameControl) {
        _checkControl(element, control, next);
        // A framework button is one control all the way down.
        children = next.copyWith(
          named: false,
          owner: rect,
          unreachable: !control.gesture && widget is! ListTile,
        );
      }
    }

    if (renderObject is RenderParagraph && !next.inIcon) {
      _checkText(element, renderObject, next);
    }

    final below = <Element>[];
    element.visitChildren(below.add);
    // While a modal barrier is up, what was painted before it can be neither seen nor used.
    var first = 0;
    if (below.length > 1) {
      final area = globalRectOf(element);
      for (var i = 1; i < below.length; i++) {
        final barrier = _barriers[below[i]];
        if (barrier != null && area != null && _covers(barrier, area)) first = i;
      }
      // A label above several controls names none of them.
      if (children.named && below.skip(first).where(_hasControl).length > 1) {
        children = children.copyWith(named: false);
      }
    }
    for (final child in below.skip(first)) {
      visit(child, children);
    }
  }

  _Control? _controlOf(Widget widget, _Scope scope) {
    if (widget is IconButton) {
      if (widget.onPressed == null && widget.onLongPress == null) return null;
      return _Control('IconButton', ownNode: true, label: widget.tooltip);
    }
    if (widget is FloatingActionButton) {
      if (widget.onPressed == null) return null;
      return _Control('FloatingActionButton', ownNode: true, label: widget.tooltip);
    }
    if (widget is ButtonStyleButton) {
      if (!widget.enabled) return null;
      return _Control(
        switch (widget) {
          ElevatedButton() => 'ElevatedButton',
          FilledButton() => 'FilledButton',
          OutlinedButton() => 'OutlinedButton',
          TextButton() => 'TextButton',
          _ => 'Button',
        },
        ownNode: true,
      );
    }
    // The whole tile toggles, so the small box or switch inside it is not a target of its own.
    if (widget is CheckboxListTile) {
      return widget.onChanged == null ? null : const _Control('CheckboxListTile');
    }
    if (widget is SwitchListTile) {
      return widget.onChanged == null ? null : const _Control('SwitchListTile');
    }
    // With a RadioGroup, onChanged is null on a tile that works.
    if (widget is RadioListTile) return const _Control('RadioListTile');
    if (widget is CupertinoSwitch) {
      return widget.onChanged == null ? null : const _Control('CupertinoSwitch');
    }
    if (widget is ListTile) {
      if (!widget.enabled || (widget.onTap == null && widget.onLongPress == null)) return null;
      return const _Control('ListTile');
    }
    if (widget is PopupMenuButton) {
      return widget.enabled ? _Control('PopupMenuButton', label: widget.tooltip) : null;
    }
    // A chip's InkWell is smaller than the area that takes the tap, so measure the chip.
    if (widget is RawChip) {
      if (!widget.isEnabled || (widget.onPressed == null && widget.onSelected == null)) return null;
      return _Control('Chip', label: widget.tooltip);
    }
    if (widget is Switch) {
      return widget.onChanged == null ? null : const _Control('Switch');
    }
    if (widget is Checkbox) {
      return widget.onChanged == null ? null : const _Control('Checkbox');
    }
    if (widget is Radio) {
      return widget.onChanged == null ? null : const _Control('Radio');
    }
    if (widget is Slider) {
      if (widget.onChanged == null) return null;
      return _Control('Slider', label: widget.label);
    }
    if (scope.inTextField) return null;
    if (widget is Semantics) {
      final p = widget.properties;
      final acts = p.button == true || p.link == true || p.onTap != null || p.onLongPress != null;
      if (!acts || p.enabled == false) return null;
      return const _Control('Semantics', gesture: true);
    }
    if (widget is InkResponse) {
      final acts = widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null ||
          widget.onTapDown != null ||
          widget.onSecondaryTap != null;
      if (!acts) return null;
      return _Control(widget is InkWell ? 'InkWell' : 'InkResponse', gesture: true);
    }
    if (widget is GestureDetector) {
      final acts = widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null ||
          widget.onTapUp != null ||
          widget.onTapDown != null ||
          widget.onSecondaryTap != null;
      return acts ? const _Control('GestureDetector', gesture: true) : null;
    }
    return null;
  }

  void _checkControl(Element element, _Control control, _Scope scope) {
    final visible = visibleRectOf(element);
    if (visible == null) return;

    if (!scope.ignored.contains(A11yRule.tapTargetSize)) {
      // The whole control, also when a part of it is scrolled away.
      final size = globalRectOf(element)!.size;
      _add(
        checkMinTapTarget(
          Size(size.width + 0.01, size.height + 0.01),
          minTapTarget: minTapTarget,
          bounds: visible,
          widgetType: control.type,
        ),
      );
    }

    final widget = element.widget;
    final silent = scope.excluded || (widget is GestureDetector && widget.excludeFromSemantics);
    if (silent || scope.ignored.contains(A11yRule.missingSemanticsLabel)) return;
    if ((scope.named && !control.ownNode) || scope.merged || _filled(control.label)) return;
    if (_hasName(element, globalRectOf(element))) return;
    _add(checkHasSemanticsLabel(null, bounds: visible, widgetType: control.type));
  }

  void _checkText(Element element, RenderParagraph paragraph, _Scope scope) {
    if (!paragraph.hasSize) return;
    final content = paragraph.text.toPlainText(includePlaceholders: false);
    // Icon fonts use private code points. They are pictures, not text.
    if (content.runes.every((c) => c <= 0x20 || (c >= 0xE000 && c <= 0xF8FF) || c >= 0xF0000)) {
      return;
    }
    final visible = visibleRectOf(element);
    if (visible == null) return;
    final type = scope.inText ? 'Text' : 'RichText';

    if (!scope.disabled && !scope.ignored.contains(A11yRule.contrastRatio)) {
      _add(_contrastIssue(element, paragraph, visible, type));
    }
    if (!scope.ignored.contains(A11yRule.textScaleOverflow)) {
      final reason = _cutOff(paragraph);
      if (reason != null) {
        _add(
          A11yIssue(
            rule: A11yRule.textScaleOverflow,
            severity: A11ySeverity.warning,
            message: 'Text "${_short(content)}" $reason.',
            bounds: visible,
            widgetType: type,
            suggestedFix: 'Let it wrap or grow: drop the fixed height or maxLines.',
          ),
        );
      }
    }
  }

  /// The worst contrast among the differently styled runs of [paragraph].
  A11yIssue? _contrastIssue(
    Element element,
    RenderParagraph paragraph,
    Rect visible,
    String type,
  ) {
    final textRect = globalRectOf(element)!;
    final scale = textRect.height / paragraph.size.height;
    A11yIssue? worst;
    var worstRatio = double.infinity;

    void run(InlineSpan span, TextStyle inherited) {
      if (span is! TextSpan) return;
      final style = inherited.merge(span.style);
      final text = span.text?.trim() ?? '';
      final color = style.color;
      // A paint or a shadow changes what is seen in ways a colour cannot tell.
      if (text.isNotEmpty &&
          color != null &&
          color.a > 0 &&
          style.foreground == null &&
          (style.shadows?.isEmpty ?? true) &&
          style.background == null) {
        final highlight = style.backgroundColor;
        var painted = resolveColors(element, textRect, color);
        if (highlight != null && highlight.a > 0) {
          // The highlight of a span lies between the text and everything else.
          final base = highlight.a == 1
              ? highlight
              : painted == null
                  ? null
                  : Color.alphaBlend(highlight, painted.background);
          painted =
              base == null ? null : (foreground: Color.alphaBlend(color, base), background: base);
        }
        if (painted != null) {
          final size = paragraph.textScaler.scale(style.fontSize ?? 14) * scale;
          final issue = checkContrast(
            painted.foreground,
            painted.background,
            minContrastRatio: minContrastRatio,
            largeText: isLargeWcagText(fontSize: size, fontWeight: style.fontWeight),
            bounds: visible,
            widgetType: type,
            description: _short(text),
          );
          final ratio = contrastRatio(painted.foreground, painted.background);
          if (issue != null && ratio < worstRatio) {
            worst = issue;
            worstRatio = ratio;
          }
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        run(child, style);
      }
    }

    run(paragraph.text, const TextStyle());
    return worst;
  }

  /// Why the text of [paragraph] cannot be read in full, or `null` if it can.
  String? _cutOff(RenderParagraph paragraph) {
    if (paragraph.overflow == TextOverflow.visible) return null;
    var hasWidgets = false;
    paragraph.text.visitChildren((span) => !(hasWidgets = span is PlaceholderSpan));
    if (hasWidgets) return null;

    final deliberate =
        paragraph.overflow == TextOverflow.ellipsis || paragraph.overflow == TextOverflow.fade;
    final wraps = paragraph.softWrap || paragraph.overflow == TextOverflow.ellipsis;

    bool fits(TextScaler scaler) {
      final painter = TextPainter(
        text: paragraph.text,
        textAlign: paragraph.textAlign,
        textDirection: paragraph.textDirection,
        textScaler: scaler,
        maxLines: paragraph.maxLines,
        locale: paragraph.locale,
        strutStyle: paragraph.strutStyle,
        textWidthBasis: paragraph.textWidthBasis,
        textHeightBehavior: paragraph.textHeightBehavior,
      )..layout(maxWidth: wraps ? paragraph.constraints.maxWidth : double.infinity);
      final result = !painter.didExceedMaxLines &&
          painter.height <= paragraph.size.height + 1 &&
          painter.width <= paragraph.size.width + 1;
      painter.dispose();
      return result;
    }

    if (fits(paragraph.textScaler)) return null;
    if (!deliberate) return 'is cut off';
    // An ellipsis is a design choice. It is a problem when larger text settings cause it.
    final scaled = paragraph.textScaler.scale(14) > 14.01;
    return scaled && fits(TextScaler.noScaling) ? 'is cut off at this text scale' : null;
  }

  /// Whether a screen reader finds words for the control at [element].
  bool _hasName(Element element, Rect? bounds) {
    var found = false;
    void walk(Element e) {
      if (found) return;
      final widget = e.widget;
      if (_isHidden(e)) return;
      if (widget is ExcludeSemantics && widget.excluding) return;
      // Another button inside keeps its name to itself.
      if (bounds != null &&
          (widget is IconButton || widget is ButtonStyleButton) &&
          !_same(globalRectOf(e), bounds)) {
        return;
      }
      if (widget is Semantics) {
        if (_nameOf(widget) != null) {
          found = true;
          return;
        }
        if (widget.excludeSemantics) return;
      }
      if (widget is Tooltip && _tooltipOf(widget) != null) found = true;
      if (widget is RichText && _filled(widget.text.toPlainText(includePlaceholders: false))) {
        found = true;
      }
      if (!found) e.visitChildren(walk);
    }

    walk(element);
    return found;
  }

  bool _hasControl(Element element) {
    final control = _controlOf(element.widget, const _Scope());
    if (control != null) return true;
    var found = false;
    element.visitChildren((child) => found = found || _hasControl(child));
    return found;
  }

  static bool _isHidden(Element element) {
    final widget = element.widget;
    // What it hides may keep its size.
    if (widget is Visibility && !widget.visible) return true;
    final renderObject = element.renderObject;
    if (renderObject == null) return false;
    final parent = renderObject.parent;
    // Asked for every widget: a page can start with some that have no render object of their own.
    if (parent is RenderIndexedStack && !_isShown(parent, renderObject)) return true;
    if (element is! RenderObjectElement) return false;
    return hidesChildren(renderObject) || (parent != null && !parent.paintsChild(renderObject));
  }

  // What an IndexedStack wraps its other pages in depends on the Flutter version.
  static bool _isShown(RenderIndexedStack stack, RenderObject page) {
    final index = stack.index;
    if (index == null) return false;
    var child = stack.firstChild;
    for (var i = 0; i < index && child != null; i++) {
      child = stack.childAfter(child);
    }
    return identical(child, page);
  }

  static String? _nameOf(Semantics widget) {
    final p = widget.properties;
    for (final text in [p.label, p.attributedLabel?.string, p.value, p.tooltip]) {
      if (_filled(text)) return text;
    }
    return null;
  }

  static String? _tooltipOf(Tooltip widget) {
    if (widget.excludeFromSemantics ?? false) return null;
    final text = widget.message ?? widget.richMessage?.toPlainText();
    return _filled(text) ? text : null;
  }

  void _add(A11yIssue? issue) {
    if (issue != null) issues.add(issue);
  }

  static bool _filled(String? value) => value != null && value.trim().isNotEmpty;

  static bool _covers(Rect outer, Rect inner) =>
      outer.left <= inner.left + 0.5 &&
      outer.top <= inner.top + 0.5 &&
      outer.right >= inner.right - 0.5 &&
      outer.bottom >= inner.bottom - 0.5;

  static bool _same(Rect? a, Rect? b) =>
      a != null &&
      b != null &&
      (a.left - b.left).abs() < 0.5 &&
      (a.top - b.top).abs() < 0.5 &&
      (a.width - b.width).abs() < 0.5 &&
      (a.height - b.height).abs() < 0.5;

  static String _short(String value) {
    final text = value.replaceAll('\n', ' ').trim();
    return text.length <= 32 ? text : '${text.substring(0, 29)}...';
  }
}
