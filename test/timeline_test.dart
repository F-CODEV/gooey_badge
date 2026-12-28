import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gooey_badge/src/animation/badge_timeline.dart';
import 'package:gooey_badge/src/painting/badge_painter.dart';

void main() {
  const timeline = BadgeTimeline(radius: 10, outward: Offset(0, -1));
  const bodySize = Size(20, 20);

  group('pillAnchor', () {
    test('is the center of a round badge', () {
      expect(
        pillAnchor(Offset.zero, bodySize, const Offset(50, 30)),
        Offset.zero,
      );
    });

    test('slides along the axis of a wide badge', () {
      const size = Size(40, 20);
      expect(
        pillAnchor(Offset.zero, size, const Offset(50, 30)),
        const Offset(10, 0),
      );
      expect(
        pillAnchor(Offset.zero, size, const Offset(-4, 30)),
        const Offset(-4, 0),
      );
    });
  });

  group('BadgeTimeline', () {
    test('appear goes from nothing to a resting badge', () {
      expect(timeline.appear(0).hasBody, isFalse);
      expect(timeline.appear(1).scale.dx, closeTo(1, 1e-6));
    });

    test('add brings one linked drop that merges', () {
      final BadgeDrop first = timeline.add(0).drops.single;
      expect(first.linked, isTrue);
      expect(first.center.dy, lessThan(-20));
      expect(timeline.add(BadgeTimeline.addContact).drops, isEmpty);
      expect(timeline.add(1).scale, const Offset(1, 1));
    });

    test('drop loses the drop and ends at rest', () {
      expect(timeline.drop(0.3).drops, isNotEmpty);
      final BadgeFrame end = timeline.drop(1);
      expect(end.drops, isEmpty);
      expect(end.scale.dx, closeTo(1, 1e-6));
      expect(end.scale.dy, closeTo(1, 1e-6));
    });

    test('remove pulls away, bursts and leaves nothing', () {
      expect(timeline.remove(0.2).body.dy, lessThan(0));
      expect(timeline.remove(0.7).drops, hasLength(7));
      expect(timeline.remove(0.7).hasBody, isFalse);
      expect(timeline.remove(1), same(BadgeFrame.empty));
    });

    test('drag keeps an anchor drop only until it breaks', () {
      BadgeFrame drag({required bool broken}) => timeline.drag(
            const Offset(40, 0),
            broken: broken,
            detachDistance: 80,
          );
      expect(drag(broken: false).drops.single.center, Offset.zero);
      expect(drag(broken: true).drops, isEmpty);
    });
  });

  test('the liquid joins the badge and its anchor until it breaks', () {
    bool filled({required bool broken}) => BadgePainter.liquidPath(
          timeline.drag(
            const Offset(60, 0),
            broken: broken,
            detachDistance: 80,
          ),
          bodySize,
          0.5,
        )!
            .contains(const Offset(30, 0));
    expect(filled(broken: false), isTrue);
    expect(filled(broken: true), isFalse);
  });
}
