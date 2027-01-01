// New Flutter versions deprecate package:flutter/material.dart, Flutter 3.27 needs it.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'geometry.dart';

/// Text colour and background as they end up on screen, both opaque.
typedef PaintedColors = ({Color foreground, Color background});

/// Works out what [foreground] text of [element] is painted on.
///
/// Walks from [element] to the root and composites every solid colour and opacity on the way.
/// Returns `null` when the background cannot be known: a picture, a gradient, a blur, a custom
/// painter, another widget painted underneath, or no opaque colour at all.
PaintedColors? resolveColors(Element element, Rect textRect, Color foreground) {
  var text = foreground;
  var background = const Color(0x00000000);
  var unknown = false;
  var child = element;

  /// Puts [color] underneath what has been collected so far.
  void under(Color color) {
    text = _blend(text, color);
    background = _blend(background, color);
  }

  /// A box of one colour, painted by [box]. Ignored if it is not behind the text.
  void fill(Color? color, Element box) {
    if (color == null || color.a == 0 || background.a == 1) return;
    final rect = globalRectOf(box);
    if (rect == null || !rect.overlaps(textRect)) return;
    if (!_covers(rect, textRect)) {
      unknown = true;
      return;
    }
    under(color);
  }

  void decoration(Decoration value, Element box) {
    if (value is BoxDecoration) {
      if (value.gradient != null || value.image != null || value.backgroundBlendMode != null) {
        unknown |= background.a < 1;
      } else {
        fill(value.color, box);
      }
    } else if (value is ShapeDecoration) {
      if (value.gradient != null || value.image != null) {
        unknown |= background.a < 1;
      } else {
        fill(value.color, box);
      }
    } else {
      unknown |= background.a < 1;
    }
  }

  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    final renderObject = ancestor is RenderObjectElement ? ancestor.renderObject : null;

    if (background.a < 1) {
      if (ancestor is RenderObjectElement && _paintsUnder(ancestor, child, textRect)) {
        unknown = true;
      }
      if (widget is ColorFiltered || widget is ImageFiltered) unknown = true;
      if (renderObject is RenderBackdropFilter || renderObject is RenderShaderMask) unknown = true;
      if (renderObject is RenderCustomPaint && renderObject.painter != null) unknown = true;
    }

    if (widget is ColoredBox) {
      fill(widget.color, ancestor);
    } else if (widget is Ink && widget.decoration != null) {
      decoration(widget.decoration!, ancestor);
    } else if (renderObject is RenderDecoratedBox) {
      if (renderObject.position == DecorationPosition.background) {
        decoration(renderObject.decoration, ancestor);
      }
    } else if (renderObject is RenderPhysicalModel) {
      fill(renderObject.color, ancestor);
    } else if (renderObject is RenderPhysicalShape) {
      fill(renderObject.color, ancestor);
    }

    final opacity = opacityOf(renderObject);
    if (opacity < 1) {
      text = text.withValues(alpha: text.a * opacity);
      background = background.withValues(alpha: background.a * opacity);
    }

    child = ancestor;
    return !unknown;
  });

  if (unknown || background.a < 0.999) return null;
  return (foreground: text, background: background);
}

Color _blend(Color top, Color bottom) {
  if (top.a == 0 && bottom.a == 0) return bottom;
  return Color.alphaBlend(top, bottom);
}

bool _covers(Rect outer, Rect inner) {
  final grown = outer.inflate(1);
  return grown.contains(inner.topLeft) &&
      grown.contains(inner.bottomRight - const Offset(0.01, 0.01));
}

/// Whether a child of [parent] that is painted before [branch] draws something under [textRect].
bool _paintsUnder(Element parent, Element branch, Rect textRect) {
  final earlier = <Element>[];
  var found = false;
  parent.visitChildren((child) {
    if (identical(child, branch)) found = true;
    if (!found) earlier.add(child);
  });
  return earlier.any((element) => _paintsInside(element, textRect));
}

bool _paintsInside(Element element, Rect textRect) {
  final widget = element.widget;
  if (element is RenderObjectElement) {
    final renderObject = element.renderObject;
    final paints = switch (renderObject) {
      RenderParagraph() || RenderEditable() || RenderImage() || TextureBox() => true,
      PlatformViewRenderBox() => true,
      RenderDecoratedBox(:final decoration) => decoration != const BoxDecoration(),
      RenderPhysicalModel(:final color) => color.a > 0,
      RenderPhysicalShape(:final color) => color.a > 0,
      RenderCustomPaint(:final painter) => painter != null,
      _ => widget is ColoredBox && widget.color.a > 0,
    };
    if (paints && (visibleRectOf(element)?.overlaps(textRect.deflate(0.5)) ?? false)) {
      return true;
    }
    if (hidesChildren(renderObject)) return false;
  }
  var result = false;
  element.visitChildren((child) => result = result || _paintsInside(child, textRect));
  return result;
}
