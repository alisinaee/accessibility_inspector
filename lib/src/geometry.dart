import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where [element] is on screen, in logical pixels, with transforms such as scale applied.
///
/// `null` for slivers and for boxes that have no size yet.
Rect? globalRectOf(Element element) {
  final box = element.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
}

/// The part of [element] that can be seen, or `null` when none of it can.
Rect? visibleRectOf(Element element) {
  var rect = globalRectOf(element);
  if (rect == null) return null;
  RenderObject child = element.findRenderObject()!;
  while (child.parent != null) {
    final parent = child.parent!;
    if (!parent.paintsChild(child) || hidesChildren(parent)) return null;
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      rect = rect!.intersect(MatrixUtils.transformRect(parent.getTransformTo(null), clip));
    }
    child = parent;
  }
  if (child is RenderView) rect = rect!.intersect(Offset.zero & child.size);
  return rect!.width > 0.5 && rect.height > 0.5 ? rect : null;
}

/// Whether nothing below [renderObject] reaches the screen. `paintsChild` does not say this for
/// slivers.
bool hidesChildren(RenderObject renderObject) =>
    opacityOf(renderObject) == 0 || (renderObject is RenderSliverOffstage && renderObject.offstage);

/// The opacity that [renderObject] adds to what is below it in the tree.
double opacityOf(RenderObject? renderObject) => switch (renderObject) {
      RenderOpacity(:final opacity) => opacity,
      RenderAnimatedOpacity(:final opacity) => opacity.value,
      RenderSliverOpacity(:final opacity) => opacity,
      RenderSliverAnimatedOpacity(:final opacity) => opacity.value,
      _ => 1,
    };
