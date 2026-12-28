# gooey_badge

Liquid notification badges for Flutter: drops merge into the bubble as the count
grows, and it tears away when you drag it off.

![Badges merging, stretching and bursting](https://raw.githubusercontent.com/F-CODEV/gooey_badge/main/doc/demo.gif)

## Features

* Liquid (metaball) animation drawn with `CustomPainter`: no shaders, no
  images and no third-party dependencies.
* A drop merges in when the count grows, falls off when it shrinks, and the
  bubble bursts at zero.
* Drag it away to dismiss it, or let go early and it springs back.
* Works on any widget, or on its own, and inside scrolling lists.
* Colors, gradients, sizes, gooeyness, spring and timing are configurable.
* Screen reader labels and dismiss action, right-to-left layouts, text scaling
  and reduced-motion support.
* Works with Material, Cupertino or plain widget apps.

## Getting started

```sh
flutter pub add gooey_badge
```

```dart
import 'package:gooey_badge/gooey_badge.dart';
```

## Usage

```dart
GooeyBadge(
  count: unread,
  // Leave it out and the badge cannot be dragged.
  onDismissed: () => setState(() => unread = 0),
  child: const Icon(Icons.mail_outline),
)
```

The badge never changes `count` by itself. If it is still above zero after
`onDismissed`, the badge comes back.

Counts above `maxCount` (99 by default) are shown as `99+`. For a plain dot:

```dart
GooeyBadge.dot(isVisible: hasNews, child: const Icon(Icons.tune))
```

Without a `child` it is a standalone bubble, handy in a `ListTile`:

```dart
ListTile(
  title: const Text('Design team'),
  trailing: SizedBox.square(
    // Room for the touch target.
    dimension: 48,
    child: Center(
      child: GooeyBadge(count: unread, onDismissed: markAsRead),
    ),
  ),
)
```

### Customize the style

Pass a `style` to one badge, or share it with `GooeyBadgeTheme`. Override only
what you need:

```dart
GooeyBadgeTheme(
  data: const GooeyBadgeStyle(
    color: Color(0xFF00796B),
    glowColor: Color(0x6600796B),
    // The color behind the badge separates it from the icon.
    borderColor: Color(0xFFFFFFFF),
    detachDistance: 120,
  ),
  child: child,
)
```

| Group | Properties |
| --- | --- |
| Color | `color`, `gradient`, `borderColor`, `borderWidth`, `glowColor`, `glowRadius` |
| Size and text | `size`, `dotSize`, `padding`, `textStyle` |
| Liquid | `gooeyness`, `detachDistance` |
| Motion | `changeDuration`, `dismissDuration`, `returnSpring`, `enableHaptics` |

Other options of `GooeyBadge`: `alignment`, `offset`, `semanticLabelBuilder`
and `dismissSemanticLabel`.

### With gooey_nav_bar

Use `iconBuilder` of [`gooey_nav_bar`](https://pub.dev/packages/gooey_nav_bar)
0.2.0 or later:

![Badges on the items of a navigation bar](https://raw.githubusercontent.com/F-CODEV/gooey_badge/main/doc/nav_bar.png)

```dart
GooeyNavItem(
  icon: Icons.chat_bubble_outline,
  // The bar only reads the label, so include the count.
  label: 'Chats, $unread unread',
  iconBuilder: (context, icon) => GooeyBadge(
    count: unread,
    onDismissed: markAllAsRead,
    child: icon,
  ),
)
```

## Things to know

* The drag is drawn on the closest `Overlay`, which any app widget provides.
* The part of the badge that sticks out of `child` can only be touched inside
  the bounds of the widgets around the badge. If it is hard to grab, give the
  badge some room, for example with a `SizedBox` and a `Center`.
* A drag that starts on a draggable badge does not scroll the list under it.
  Taps still reach the widgets below.

## Example

The [`example`](https://github.com/F-CODEV/gooey_badge/tree/main/example) app
lets you change the count, the color, the gooeyness and the detach distance,
and shows badges in a list and in a navigation bar.

## Issues and contributions

Please use the
[issue tracker](https://github.com/F-CODEV/gooey_badge/issues).
