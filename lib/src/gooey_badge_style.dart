import 'dart:ui' show FontFeature, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The look and motion of a `GooeyBadge`.
///
/// Every value has a default, so override only what you need:
///
/// ```dart
/// const GooeyBadgeStyle(color: Color(0xFF00695C), detachDistance: 120)
/// ```
@immutable
class GooeyBadgeStyle {
  /// Creates a style.
  const GooeyBadgeStyle({
    this.color = const Color(0xFFD6246E),
    this.gradient,
    this.textStyle = const TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 12,
      fontWeight: FontWeight.w700,
      height: 1.15,
      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      decoration: TextDecoration.none,
    ),
    this.size = 20,
    this.dotSize = 10,
    this.padding = 6,
    this.borderColor,
    this.borderWidth = 2,
    this.glowColor = const Color(0x66D6246E),
    this.glowRadius = 6,
    this.gooeyness = 0.5,
    this.detachDistance = 80,
    this.changeDuration = const Duration(milliseconds: 550),
    this.dismissDuration = const Duration(milliseconds: 450),
    this.returnSpring = const SpringDescription(
      mass: 1,
      stiffness: 500,
      damping: 18,
    ),
    this.enableHaptics = true,
  });

  /// Fill color. Ignored when [gradient] is set.
  final Color color;

  /// Gradient fill.
  final Gradient? gradient;

  /// Style of the count. It is merged over the ambient [DefaultTextStyle].
  final TextStyle textStyle;

  /// Height of the badge, and its width while the count is short. It grows
  /// when the text needs more room.
  final double size;

  /// Diameter of the `GooeyBadge.dot` variant.
  final double dotSize;

  /// Horizontal space around the count in wide badges.
  final double padding;

  /// Color of the ring around the badge. No ring when `null`; the color of the
  /// surface behind the badge usually looks best.
  final Color? borderColor;

  /// Width of that ring.
  final double borderWidth;

  /// Color of the glow.
  final Color glowColor;

  /// Blur radius of the glow. 0 disables it.
  final double glowRadius;

  /// Thickness of the liquid necks, from 0 (thin) to 1 (thick).
  final double gooeyness;

  /// How far the badge must be dragged to tear it off.
  final double detachDistance;

  /// Duration of the animations played when the count changes.
  final Duration changeDuration;

  /// Duration of the animation that removes the badge.
  final Duration dismissDuration;

  /// Spring that pulls the badge back when it is released too close.
  final SpringDescription returnSpring;

  /// Whether tearing off the badge produces a light haptic.
  final bool enableHaptics;

  /// Returns a copy with the given values replaced.
  GooeyBadgeStyle copyWith({
    Color? color,
    Gradient? gradient,
    TextStyle? textStyle,
    double? size,
    double? dotSize,
    double? padding,
    Color? borderColor,
    double? borderWidth,
    Color? glowColor,
    double? glowRadius,
    double? gooeyness,
    double? detachDistance,
    Duration? changeDuration,
    Duration? dismissDuration,
    SpringDescription? returnSpring,
    bool? enableHaptics,
  }) {
    return GooeyBadgeStyle(
      color: color ?? this.color,
      gradient: gradient ?? this.gradient,
      textStyle: textStyle ?? this.textStyle,
      size: size ?? this.size,
      dotSize: dotSize ?? this.dotSize,
      padding: padding ?? this.padding,
      borderColor: borderColor ?? this.borderColor,
      borderWidth: borderWidth ?? this.borderWidth,
      glowColor: glowColor ?? this.glowColor,
      glowRadius: glowRadius ?? this.glowRadius,
      gooeyness: gooeyness ?? this.gooeyness,
      detachDistance: detachDistance ?? this.detachDistance,
      changeDuration: changeDuration ?? this.changeDuration,
      dismissDuration: dismissDuration ?? this.dismissDuration,
      returnSpring: returnSpring ?? this.returnSpring,
      enableHaptics: enableHaptics ?? this.enableHaptics,
    );
  }

  /// Interpolates between two styles, for animated theme changes.
  static GooeyBadgeStyle lerp(GooeyBadgeStyle a, GooeyBadgeStyle b, double t) {
    final GooeyBadgeStyle step = t < 0.5 ? a : b;
    return GooeyBadgeStyle(
      color: Color.lerp(a.color, b.color, t)!,
      gradient: Gradient.lerp(a.gradient, b.gradient, t),
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t)!,
      size: lerpDouble(a.size, b.size, t)!,
      dotSize: lerpDouble(a.dotSize, b.dotSize, t)!,
      padding: lerpDouble(a.padding, b.padding, t)!,
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      borderWidth: lerpDouble(a.borderWidth, b.borderWidth, t)!,
      glowColor: Color.lerp(a.glowColor, b.glowColor, t)!,
      glowRadius: lerpDouble(a.glowRadius, b.glowRadius, t)!,
      gooeyness: lerpDouble(a.gooeyness, b.gooeyness, t)!,
      detachDistance: lerpDouble(a.detachDistance, b.detachDistance, t)!,
      changeDuration: step.changeDuration,
      dismissDuration: step.dismissDuration,
      returnSpring: step.returnSpring,
      enableHaptics: step.enableHaptics,
    );
  }

  List<Object?> get _values => <Object?>[
        color,
        gradient,
        textStyle,
        size,
        dotSize,
        padding,
        borderColor,
        borderWidth,
        glowColor,
        glowRadius,
        gooeyness,
        detachDistance,
        changeDuration,
        dismissDuration,
        returnSpring.mass,
        returnSpring.stiffness,
        returnSpring.damping,
        enableHaptics,
      ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GooeyBadgeStyle && listEquals(_values, other._values);

  @override
  int get hashCode => Object.hashAll(_values);
}
