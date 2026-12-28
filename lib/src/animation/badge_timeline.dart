import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// A drop of liquid around the badge.
class BadgeDrop {
  /// Creates a drop.
  const BadgeDrop(this.center, this.radius, {this.linked = false});

  /// Center, relative to the resting place of the badge.
  final Offset center;

  /// Radius.
  final double radius;

  /// Whether a neck may join it to the badge.
  final bool linked;
}

/// Everything to draw at one instant.
class BadgeFrame {
  /// Creates a frame. The defaults are a badge at rest.
  const BadgeFrame({
    this.body = Offset.zero,
    this.scale = const Offset(1, 1),
    this.drops = const <BadgeDrop>[],
    this.opacity = 1,
  });

  /// A frame with nothing in it.
  static const BadgeFrame empty = BadgeFrame(scale: Offset.zero);

  /// Center of the badge, relative to its resting place.
  final Offset body;

  /// Horizontal and vertical scale of the badge. Zero hides it.
  final Offset scale;

  /// Drops around the badge.
  final List<BadgeDrop> drops;

  /// Opacity of everything.
  final double opacity;

  /// Whether the badge itself is drawn.
  bool get hasBody => scale.dx > 0 && scale.dy > 0;
}

/// The point of the axis of a pill that is closest to [toward].
///
/// The liquid neck of a wide badge starts here instead of at its center.
Offset pillAnchor(Offset center, Size size, Offset toward) {
  final double half = math.max(0, (size.width - size.height) / 2);
  return Offset(
    toward.dx.clamp(center.dx - half, center.dx + half),
    center.dy,
  );
}

double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// Maps animation values to the shape of the badge.
class BadgeTimeline {
  /// Creates the timeline of a badge of [radius] that breaks up toward
  /// [outward], a unit vector pointing away from the decorated widget.
  const BadgeTimeline({required this.radius, required this.outward});

  /// Half the height of the badge.
  final double radius;

  /// Direction away from the decorated widget.
  final Offset outward;

  /// When the incoming drop of [add] touches the badge.
  static const double addContact = 0.45;

  /// When the outgoing drop of [drop] leaves the badge.
  static const double dropContact = 0.15;

  /// The badge grows from nothing, overshooting a little.
  BadgeFrame appear(double t) {
    final double s = Curves.easeOutBack.transform(t);
    return BadgeFrame(scale: Offset(s, s));
  }

  /// A drop flies in and merges, then the badge wobbles.
  BadgeFrame add(double t) {
    if (t < addContact) {
      final double p = Curves.easeInQuad.transform(t / addContact);
      final Offset center = outward * (radius * 3.4 * (1 - p));
      return BadgeFrame(
        drops: <BadgeDrop>[BadgeDrop(center, radius * 0.55, linked: true)],
      );
    }
    final double s = _part(t, addContact, 1);
    final double wobble = 0.24 * math.sin(s * 3 * math.pi) * (1 - s);
    return BadgeFrame(scale: Offset(1 + wobble, 1 - wobble * 0.5));
  }

  /// A drop leaves the badge, falls and shrinks.
  BadgeFrame drop(double t) {
    final double p = Curves.easeInCubic.transform(_part(t, 0, 1));
    final Offset center = Offset(outward.dx * radius * 1.2, radius * 4) * p;
    final double size = radius * 0.6 * (1 - _part(t, 0.55, 1));
    final double squash = 0.14 * math.sin(_part(t, 0, 0.6) * math.pi);
    return BadgeFrame(
      scale: Offset(1 - squash * 0.5, 1 + squash),
      drops: <BadgeDrop>[
        if (size > 0.5) BadgeDrop(center, size, linked: true),
      ],
    );
  }

  static const double _detach = 0.4;

  /// The badge pulls away from its place and bursts.
  BadgeFrame remove(double t) {
    final Offset away = outward * (radius * 2.6);
    if (t >= _detach) return burst(_part(t, _detach, 1), at: away);
    final double p = Curves.easeInQuad.transform(t / _detach);
    return BadgeFrame(
      body: away * p,
      scale: Offset(1 - 0.15 * p, 1 - 0.15 * p),
      drops: <BadgeDrop>[
        BadgeDrop(Offset.zero, radius * (0.8 - 0.55 * p), linked: true),
      ],
    );
  }

  static const int _particles = 7;

  /// Droplets flying out from [at].
  BadgeFrame burst(double t, {required Offset at}) {
    if (t >= 1) return BadgeFrame.empty;
    final double p = Curves.easeOutCubic.transform(t);
    return BadgeFrame(
      scale: Offset.zero,
      opacity: 1 - t * t,
      drops: <BadgeDrop>[
        for (var i = 0; i < _particles; i++)
          BadgeDrop(
            at +
                Offset.fromDirection(
                  0.3 + i * 2 * math.pi / _particles,
                  radius * (0.4 + 2.4 * p),
                ),
            radius * (i.isEven ? 0.42 : 0.3) * (1 - t),
          ),
      ],
    );
  }

  /// The badge held at [position]. While not [broken], it stays joined to a
  /// shrinking drop left in its place.
  BadgeFrame drag(
    Offset position, {
    required bool broken,
    required double detachDistance,
  }) {
    final double pull = (position.distance / detachDistance).clamp(0.0, 1.0);
    return BadgeFrame(
      body: position,
      drops: <BadgeDrop>[
        if (!broken)
          BadgeDrop(Offset.zero, radius * (0.9 - 0.55 * pull), linked: true),
      ],
    );
  }
}
