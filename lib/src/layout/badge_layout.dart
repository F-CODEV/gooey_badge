import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The two children of a [BadgeLayout].
enum BadgeSlot {
  /// The decorated widget.
  child,

  /// The bubble.
  badge,
}

/// Places the badge on a corner of the child, without changing its size.
class BadgeLayout
    extends SlottedMultiChildRenderObjectWidget<BadgeSlot, RenderBox> {
  /// Creates the layout.
  const BadgeLayout({
    super.key,
    required this.alignment,
    required this.offset,
    required this.badge,
    this.child,
    this.onPointerDown,
  });

  /// Where the badge sits on the child.
  final Alignment alignment;

  /// Extra displacement of the badge.
  final Offset offset;

  /// The bubble.
  final Widget badge;

  /// The decorated widget, if any.
  final Widget? child;

  /// Called when a pointer lands on the badge. `null` makes it untouchable.
  final ValueChanged<PointerDownEvent>? onPointerDown;

  @override
  Iterable<BadgeSlot> get slots => BadgeSlot.values;

  @override
  Widget? childForSlot(BadgeSlot slot) => switch (slot) {
        BadgeSlot.child => child,
        BadgeSlot.badge => badge,
      };

  @override
  RenderBadgeLayout createRenderObject(BuildContext context) =>
      RenderBadgeLayout(
        alignment: alignment,
        offset: offset,
        onPointerDown: onPointerDown,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBadgeLayout renderObject,
  ) {
    renderObject
      ..alignment = alignment
      ..offset = offset
      ..onPointerDown = onPointerDown;
  }
}

/// Render object of a [BadgeLayout].
class RenderBadgeLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<BadgeSlot, RenderBox> {
  /// Creates the render object.
  RenderBadgeLayout({
    required Alignment alignment,
    required Offset offset,
    this.onPointerDown,
  })  : _alignment = alignment,
        _offset = offset;

  /// Smallest touch target of a draggable badge.
  static const double minHitSize = 44;

  /// See [BadgeLayout.onPointerDown].
  ValueChanged<PointerDownEvent>? onPointerDown;

  /// See [BadgeLayout.alignment].
  Alignment get alignment => _alignment;
  Alignment _alignment;
  set alignment(Alignment value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  /// See [BadgeLayout.offset].
  Offset get offset => _offset;
  Offset _offset;
  set offset(Offset value) {
    if (value == _offset) return;
    _offset = value;
    markNeedsLayout();
  }

  RenderBox? get _child => childForSlot(BadgeSlot.child);
  RenderBox get _badge => childForSlot(BadgeSlot.badge)!;

  // Painting order. Either slot may still be empty while they are being set.
  @override
  Iterable<RenderBox> get children {
    final RenderBox? child = _child;
    final RenderBox? badge = childForSlot(BadgeSlot.badge);
    return <RenderBox>[if (child != null) child, if (badge != null) badge];
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  static Offset _offsetOf(RenderBox box) =>
      (box.parentData! as BoxParentData).offset;

  RenderBox get _sizing => _child ?? _badge;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _sizing.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sizing.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _sizing.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _sizing.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final RenderBox? child = _child;
    if (child != null) return child.getDryLayout(constraints);
    return constraints.constrain(_badge.getDryLayout(const BoxConstraints()));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _child?.getDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) =>
      _child?.getDryBaseline(constraints, baseline);

  @override
  void performLayout() {
    final RenderBox badge = _badge;
    final RenderBox? child = _child;
    badge.layout(const BoxConstraints(), parentUsesSize: true);

    final Offset center;
    if (child == null) {
      size = constraints.constrain(badge.size);
      center = size.center(Offset.zero) + offset;
    } else {
      child.layout(constraints, parentUsesSize: true);
      size = child.size;
      (child.parentData! as BoxParentData).offset = Offset.zero;
      // A wide badge keeps its inner end on the corner and grows outward.
      final double extra = math.max(0, badge.size.width - badge.size.height);
      center = alignment.alongSize(size) +
          offset +
          Offset(alignment.x * extra / 2, 0);
    }
    (badge.parentData! as BoxParentData).offset =
        center - badge.size.center(Offset.zero);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final RenderBox box in children) {
      context.paintChild(box, offset + _offsetOf(box));
    }
  }

  Rect get _hitRect {
    final Rect badge = _offsetOf(_badge) & _badge.size;
    return Rect.fromCenter(
      center: badge.center,
      width: math.max(badge.width, minHitSize),
      height: math.max(badge.height, minHitSize),
    );
  }

  // The badge may stick out of this box, so its area is checked separately.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final bool onBadge = onPointerDown != null && _hitRect.contains(position);
    final bool inside = size.contains(position);
    if (!onBadge && !inside) return false;

    var hit = false;
    for (final RenderBox box in children.toList().reversed) {
      hit = result.addWithPaintOffset(
        offset: _offsetOf(box),
        position: position,
        hitTest: (BoxHitTestResult result, Offset local) =>
            box.hitTest(result, position: local),
      );
      if (hit) break;
    }
    if (!hit && !onBadge) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent && _hitRect.contains(entry.localPosition)) {
      onPointerDown?.call(event);
    }
  }
}
