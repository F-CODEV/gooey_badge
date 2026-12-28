import 'package:flutter/widgets.dart';

import '../animation/badge_timeline.dart';
import '../gooey_badge_style.dart';
import 'metaball.dart';

/// Paints one frame of a badge, with its resting place at the center of the
/// canvas.
class BadgePainter extends CustomPainter {
  /// Creates the painter.
  const BadgePainter({
    required this.frame,
    required this.style,
    required this.bodySize,
    required this.text,
    required this.textStyle,
    required this.textScaler,
    required this.textDirection,
  });

  /// What to paint.
  final BadgeFrame frame;

  /// Colors and gooeyness.
  final GooeyBadgeStyle style;

  /// Size of the badge at rest.
  final Size bodySize;

  /// The count, or `null` for a dot.
  final String? text;

  /// Style of [text].
  final TextStyle textStyle;

  /// Scale of [text].
  final TextScaler textScaler;

  /// Direction of [text].
  final TextDirection textDirection;

  /// The outline of everything liquid in [frame].
  static Path? liquidPath(BadgeFrame frame, Size bodySize, double gooeyness) {
    Path? liquid;
    void add(Path part) {
      liquid = liquid == null
          ? part
          : Path.combine(PathOperation.union, liquid!, part);
    }

    final Size body = Size(
      bodySize.width * frame.scale.dx,
      bodySize.height * frame.scale.dy,
    );
    final bool hasBody = frame.hasBody && !body.isEmpty;
    if (hasBody) {
      add(
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: frame.body,
                width: body.width,
                height: body.height,
              ),
              Radius.circular(body.shortestSide / 2),
            ),
          ),
      );
    }
    for (final BadgeDrop drop in frame.drops) {
      if (drop.radius <= 0) continue;
      add(Path()
        ..addOval(Rect.fromCircle(center: drop.center, radius: drop.radius)));
      if (!hasBody || !drop.linked) continue;
      final Path? neck = metaballBridge(
        pillAnchor(frame.body, body, drop.center),
        body.height / 2,
        drop.center,
        drop.radius,
        spread: gooeyness.clamp(0.0, 1.0),
        maxDistance: double.infinity,
      );
      if (neck != null) add(neck);
    }
    return liquid;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Path? path = liquidPath(frame, bodySize, style.gooeyness);
    if (path == null || frame.opacity <= 0) return;
    final Rect bounds = path.getBounds();
    final double opacity = frame.opacity.clamp(0.0, 1.0);

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (opacity < 1) {
      canvas.saveLayer(
        bounds.inflate(style.glowRadius * 2 + style.borderWidth + 4),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
    if (style.glowRadius > 0) {
      canvas.drawPath(
        path.shift(const Offset(0, 2)),
        Paint()
          ..color = style.glowColor
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, style.glowRadius * 0.6),
      );
    }
    final Color? border = style.borderColor;
    if (border != null && style.borderWidth > 0) {
      // Twice as wide: the fill covers the inner half.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = style.borderWidth * 2
          ..strokeJoin = StrokeJoin.round
          ..color = border,
      );
    }
    final Gradient? gradient = style.gradient;
    canvas.drawPath(
      path,
      Paint()
        ..color = gradient == null ? style.color : const Color(0xFF000000)
        ..shader = gradient?.createShader(bounds),
    );
    _paintText(canvas);
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }

  void _paintText(Canvas canvas) {
    final String? value = text;
    if (value == null || !frame.hasBody) return;
    final painter = TextPainter(
      text: TextSpan(text: value, style: textStyle),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    canvas.save();
    canvas.translate(frame.body.dx, frame.body.dy);
    canvas.scale(frame.scale.dx, frame.scale.dy);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(BadgePainter oldDelegate) => true;
}
