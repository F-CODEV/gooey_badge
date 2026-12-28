import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'animation/badge_timeline.dart';
import 'gooey_badge_style.dart';
import 'gooey_badge_theme.dart';
import 'layout/badge_layout.dart';
import 'painting/badge_painter.dart';

/// A notification bubble that behaves like liquid.
///
/// A drop merges into it when [count] grows, a drop falls off when it
/// shrinks, and it bursts when it reaches zero. With [onDismissed] the user can
/// also drag it away.
///
/// ```dart
/// GooeyBadge(
///   count: unread,
///   onDismissed: () => setState(() => unread = 0),
///   child: const Icon(Icons.mail_outline),
/// )
/// ```
///
/// Dragging draws on the closest [Overlay], which any app widget provides.
class GooeyBadge extends StatefulWidget {
  /// Creates a badge showing [count]. It is hidden while [count] is zero.
  const GooeyBadge({
    super.key,
    required this.count,
    this.child,
    this.maxCount = 99,
    this.alignment = AlignmentDirectional.topEnd,
    this.offset = Offset.zero,
    this.style,
    this.onDismissed,
    this.semanticLabelBuilder,
    this.dismissSemanticLabel = 'Dismiss notifications',
  })  : assert(count >= 0, 'count cannot be negative.'),
        assert(maxCount > 0, 'maxCount must be positive.'),
        _isDot = false;

  /// Creates a small dot without a number.
  const GooeyBadge.dot({
    super.key,
    required bool isVisible,
    this.child,
    this.alignment = AlignmentDirectional.topEnd,
    this.offset = Offset.zero,
    this.style,
    this.onDismissed,
    this.semanticLabelBuilder,
    this.dismissSemanticLabel = 'Dismiss notifications',
  })  : count = isVisible ? 1 : 0,
        maxCount = 1,
        _isDot = true;

  /// Number of notifications. This widget never changes it by itself.
  final int count;

  /// The decorated widget. Without one, the badge is a standalone bubble that
  /// takes no space while hidden.
  final Widget? child;

  /// Larger counts are shown as this number followed by a `+`.
  final int maxCount;

  /// Where the badge sits on [child].
  final AlignmentGeometry alignment;

  /// Moves the badge, in pixels. A positive `dx` points to the end side, so it
  /// mirrors in right-to-left layouts.
  final Offset offset;

  /// Look and motion. Defaults to the closest [GooeyBadgeTheme], then to
  /// `const GooeyBadgeStyle()`.
  final GooeyBadgeStyle? style;

  /// Called when the user tears the badge off, or dismisses it with a screen
  /// reader. Set [count] to zero here; otherwise the badge comes back.
  ///
  /// The badge cannot be dragged when this is `null`.
  final VoidCallback? onDismissed;

  /// What screen readers announce. Defaults to `'3 notifications'`, or
  /// `'New notifications'` for a dot.
  final String Function(int count)? semanticLabelBuilder;

  /// Name of the screen reader action that calls [onDismissed].
  final String dismissSemanticLabel;

  final bool _isDot;

  @override
  State<GooeyBadge> createState() => _GooeyBadgeState();
}

enum _Phase { hidden, idle, appear, add, drop, remove, drag, spring, burst }

class _GooeyBadgeState extends State<GooeyBadge> with TickerProviderStateMixin {
  // Drives appear, add, drop, remove and burst. Reduced motion is handled here
  // with plain fades.
  late final AnimationController _change = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onChangeStatus);

  // Drives the return of a released badge.
  late final AnimationController _spring = AnimationController.unbounded(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  final ValueNotifier<Offset> _drag = ValueNotifier<Offset>(Offset.zero);
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final GlobalKey _anchorKey = GlobalKey();
  ImmediateMultiDragGestureRecognizer? _recognizer;

  _Phase _phase = _Phase.hidden;
  int _fromCount = 0;
  Offset _springFrom = Offset.zero;
  Offset _popAt = Offset.zero;
  Offset _grabbedAt = Offset.zero;
  Offset _dragBase = Offset.zero;
  bool _broken = false;
  // Whether the overlay, instead of the badge itself, is painting.
  bool _inOverlay = false;

  GooeyBadgeStyle _style = const GooeyBadgeStyle();
  bool _reducedMotion = false;

  static const Duration _fade = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
    _phase = widget.count > 0 ? _Phase.idle : _Phase.hidden;
    _fromCount = widget.count;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateStyle();
    _recognizer?.gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
  }

  @override
  void didUpdateWidget(GooeyBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateStyle();
    if (oldWidget.count != widget.count) _onCountChanged(oldWidget.count);
  }

  void _updateStyle() {
    _style = widget.style ??
        GooeyBadgeTheme.maybeOf(context) ??
        const GooeyBadgeStyle();
    _reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    _recognizer?.dispose();
    _change.dispose();
    _spring.dispose();
    _drag.dispose();
    super.dispose();
  }

  // Runs while the widget tree is being built: no setState needed, and the
  // overlay can only be hidden afterwards.
  void _onCountChanged(int old) {
    final int count = widget.count;
    switch (_phase) {
      case _Phase.drag || _Phase.spring:
        // A live drag only needs the new text, unless nothing is left.
        if (count > 0) return;
        _popAt = _position;
        _spring.stop();
        _start(_Phase.burst);
      case _Phase.burst:
        if (count > 0) _appear();
      case _:
        if (count == 0) {
          if (_phase == _Phase.hidden) return;
          _fromCount = old;
          _start(_Phase.remove);
        } else if (old == 0 ||
            _phase == _Phase.hidden ||
            _phase == _Phase.remove) {
          _appear();
        } else if (!widget._isDot &&
            !((_phase == _Phase.add || _phase == _Phase.drop) &&
                _change.isAnimating)) {
          // A running change is left alone: it ends showing the latest count.
          _fromCount = old;
          _start(count > old ? _Phase.add : _Phase.drop);
        }
    }
  }

  void _appear() {
    if (_inOverlay) {
      _inOverlay = false;
      _hidePortal();
    }
    _start(_Phase.appear);
  }

  void _start(_Phase phase) {
    _phase = phase;
    _change.duration = _reducedMotion
        ? _fade
        : switch (phase) {
            _Phase.remove || _Phase.burst => _style.dismissDuration,
            _ => _style.changeDuration,
          };
    _change.forward(from: 0);
  }

  void _onChangeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() {
      switch (_phase) {
        case _Phase.appear || _Phase.add || _Phase.drop:
          _phase = _Phase.idle;
        case _Phase.remove:
          _phase = _Phase.hidden;
        case _Phase.burst:
          if (_inOverlay) {
            _inOverlay = false;
            _hidePortal();
          }
          _phase = _Phase.hidden;
          // The parent kept the count: bring the badge back.
          if (widget.count > 0) _start(_Phase.appear);
        case _:
          break;
      }
    });
  }

  void _hidePortal() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_inOverlay && _portal.isShowing) _portal.hide();
      });
    } else if (_portal.isShowing) {
      _portal.hide();
    }
  }

  void _haptic() {
    if (_style.enableHaptics) HapticFeedback.lightImpact();
  }

  // Dragging.

  bool get _draggable =>
      widget.onDismissed != null &&
      widget.count > 0 &&
      _phase != _Phase.drag &&
      _phase != _Phase.burst;

  void _onPointerDown(PointerDownEvent event) {
    // Accepts as early as a scroll view does, and is asked first for being
    // deeper in the tree, so a drag on the badge does not scroll.
    (_recognizer ??= ImmediateMultiDragGestureRecognizer(debugOwner: this)
          ..onStart = _startDrag
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context))
        .addPointer(event);
  }

  RenderBox? get _anchor =>
      _anchorKey.currentContext?.findRenderObject() as RenderBox?;

  Drag? _startDrag(Offset globalPosition) {
    if (!mounted || !_draggable) return null;
    final RenderBox? anchor = _anchor;
    if (anchor == null) return null;

    // A badge caught on its way back continues from where it is.
    _dragBase = _phase == _Phase.spring ? _position : Offset.zero;
    _grabbedAt = anchor.globalToLocal(globalPosition);
    _change.stop();
    _spring.stop();
    _drag.value = _dragBase;
    _broken = _dragBase.distance > _style.detachDistance;
    setState(() {
      _phase = _Phase.drag;
      _inOverlay = Overlay.maybeOf(context) != null;
    });
    if (_inOverlay && !_portal.isShowing) _portal.show();
    return _BadgeDrag(this, globalPosition);
  }

  void _updateDrag(Offset globalPosition) {
    final RenderBox? anchor = _anchor;
    if (!mounted || _phase != _Phase.drag || anchor == null) return;
    _drag.value = _dragBase + anchor.globalToLocal(globalPosition) - _grabbedAt;
    if (!_broken && _drag.value.distance > _style.detachDistance) {
      _broken = true;
      _haptic();
    }
  }

  void _endDrag() {
    if (!mounted || _phase != _Phase.drag) return;
    if (_drag.value.distance >= _style.detachDistance) {
      _dismiss(at: _drag.value);
    } else {
      _springBack();
    }
  }

  void _cancelDrag() {
    if (mounted && _phase == _Phase.drag) _springBack();
  }

  void _dismiss({required Offset at}) {
    _popAt = at;
    _haptic();
    setState(() => _start(_Phase.burst));
    // Last: it may remove this widget.
    widget.onDismissed?.call();
  }

  void _springBack() {
    _springFrom = _drag.value;
    if (_reducedMotion || _springFrom == Offset.zero) {
      _settle();
      return;
    }
    setState(() => _phase = _Phase.spring);
    _spring.value = 1;
    _spring
        .animateWith(SpringSimulation(_style.returnSpring, 1, 0, 0))
        .then((_) {
      if (mounted && _phase == _Phase.spring) _settle();
    });
  }

  void _settle() {
    setState(() {
      _phase = _Phase.idle;
      _inOverlay = false;
    });
    _hidePortal();
  }

  /// Where a dragged or returning badge is.
  Offset get _position =>
      _phase == _Phase.spring ? _springFrom * _spring.value : _drag.value;

  // Building.

  int get _shownCount => switch (_phase) {
        _Phase.add when _change.value < BadgeTimeline.addContact => _fromCount,
        _Phase.drop when _change.value < BadgeTimeline.dropContact =>
          _fromCount,
        _Phase.remove => _fromCount,
        _ => widget.count,
      };

  String? get _text {
    if (widget._isDot) return null;
    final int count = _shownCount;
    return count > widget.maxCount ? '${widget.maxCount}+' : '$count';
  }

  BadgeFrame _frame(BadgeTimeline timeline) {
    final double t = _change.value;
    if (_reducedMotion) {
      switch (_phase) {
        case _Phase.appear:
          return BadgeFrame(opacity: t);
        case _Phase.remove:
          return BadgeFrame(opacity: 1 - t);
        case _Phase.burst:
          return BadgeFrame(body: _popAt, opacity: 1 - t);
        case _Phase.add || _Phase.drop:
          return const BadgeFrame();
        case _:
          break;
      }
    }
    return switch (_phase) {
      _Phase.hidden => BadgeFrame.empty,
      _Phase.idle => const BadgeFrame(),
      _Phase.appear => timeline.appear(t),
      _Phase.add => timeline.add(t),
      _Phase.drop => timeline.drop(t),
      _Phase.remove => timeline.remove(t),
      _Phase.burst => timeline.burst(t, at: _popAt),
      _Phase.drag => timeline.drag(
          _position,
          broken: _broken,
          detachDistance: _style.detachDistance,
        ),
      _Phase.spring => timeline.drag(
          _position,
          broken: false,
          detachDistance: _style.detachDistance,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection direction = Directionality.of(context);
    final Alignment alignment = widget.alignment.resolve(direction);
    final Offset offset = direction == TextDirection.rtl
        ? Offset(-widget.offset.dx, widget.offset.dy)
        : widget.offset;
    final double length = Offset(alignment.x, alignment.y).distance;
    final Offset outward = length == 0
        ? const Offset(0, -1)
        : Offset(alignment.x, alignment.y) / length;

    final bool visible = widget.count > 0;
    // Nothing may wrap the layout: a proxy box would stop the touches on the
    // part of the badge that sticks out.
    return BadgeLayout(
      alignment: alignment,
      offset: offset,
      onPointerDown:
          visible && widget.onDismissed != null ? _onPointerDown : null,
      badge: Semantics(
        label: visible
            ? widget.semanticLabelBuilder?.call(widget.count) ?? _defaultLabel
            : null,
        customSemanticsActions: visible && widget.onDismissed != null
            ? <CustomSemanticsAction, VoidCallback>{
                CustomSemanticsAction(label: widget.dismissSemanticLabel): () {
                  if (_draggable) _dismiss(at: Offset.zero);
                },
              }
            : null,
        child: _buildBadge(context, direction, outward),
      ),
      child: widget.child,
    );
  }

  String get _defaultLabel {
    if (widget._isDot) return 'New notifications';
    return widget.count == 1
        ? '1 notification'
        : '${widget.count} notifications';
  }

  Widget _buildBadge(
    BuildContext context,
    TextDirection direction,
    Offset outward,
  ) {
    final GooeyBadgeStyle style = _style;
    final TextStyle textStyle =
        DefaultTextStyle.of(context).style.merge(style.textStyle);
    final TextScaler textScaler = MediaQuery.textScalerOf(context);

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_change, _spring, _drag]),
      builder: (BuildContext context, _) {
        final String? text = _text;
        final bool hidden = _phase == _Phase.hidden;

        var width = style.dotSize;
        var height = style.dotSize;
        if (text != null) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: textStyle),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          height = math.max(style.size, painter.height + 2);
          width = text.length == 1
              ? height
              : math.max(height, painter.width + style.padding * 2);
          painter.dispose();
        }

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: width),
          duration: hidden || _phase == _Phase.appear || _reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double width, _) {
            final size = Size(width, height);
            BadgePainter painter(BadgeFrame frame) => BadgePainter(
                  frame: frame,
                  style: style,
                  bodySize: size,
                  text: text,
                  textStyle: textStyle,
                  textScaler: textScaler,
                  textDirection: direction,
                );
            final BadgeFrame frame = _frame(
              BadgeTimeline(radius: height / 2, outward: outward),
            );

            return OverlayPortal(
              controller: _portal,
              overlayChildBuilder: (_) => _buildOverlay(painter(frame)),
              child: CompositedTransformTarget(
                link: _link,
                child: SizedBox.fromSize(
                  key: _anchorKey,
                  size: hidden ? Size.zero : size,
                  child: MouseRegion(
                    cursor: widget.onDismissed != null && !hidden
                        ? SystemMouseCursors.grab
                        : MouseCursor.defer,
                    child: CustomPaint(
                      painter: painter(_inOverlay ? BadgeFrame.empty : frame),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOverlay(BadgePainter painter) {
    if (!_inOverlay) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        targetAnchor: Alignment.center,
        followerAnchor: Alignment.center,
        child: IgnorePointer(child: CustomPaint(painter: painter)),
      ),
    );
  }
}

class _BadgeDrag extends Drag {
  _BadgeDrag(this.state, this._pointer);

  final _GooeyBadgeState state;

  // Added up from the deltas: the first update of a multi-drag reports where
  // the pointer went down, not where it is.
  Offset _pointer;

  @override
  void update(DragUpdateDetails details) =>
      state._updateDrag(_pointer += details.delta);

  @override
  void end(DragEndDetails details) => state._endDrag();

  @override
  void cancel() => state._cancelDrag();
}
