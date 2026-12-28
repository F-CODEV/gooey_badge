import 'package:flutter/widgets.dart';

import 'gooey_badge_style.dart';

/// Provides a [GooeyBadgeStyle] to every `GooeyBadge` below it.
///
/// A style passed directly to a `GooeyBadge` takes precedence.
class GooeyBadgeTheme extends InheritedTheme {
  /// Creates a theme for the badges in [child].
  const GooeyBadgeTheme({
    super.key,
    required this.data,
    required super.child,
  });

  /// The style shared with descendants.
  final GooeyBadgeStyle data;

  /// The closest style above [context], if any.
  static GooeyBadgeStyle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GooeyBadgeTheme>()?.data;

  @override
  bool updateShouldNotify(GooeyBadgeTheme oldWidget) => data != oldWidget.data;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      GooeyBadgeTheme(data: data, child: child);
}
