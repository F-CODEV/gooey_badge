import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gooey_badge/gooey_badge.dart';
import 'package:gooey_badge/src/painting/badge_painter.dart';

const Key _child = Key('child');

/// Hosts a badge and lets a test change its count.
class _Host {
  _Host(this.count);

  final ValueNotifier<int> count;
  int dismissed = 0;
  int tapped = 0;
}

Widget _app(
  Widget child, {
  bool reducedMotion = false,
  TextDirection direction = TextDirection.ltr,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reducedMotion,
          textScaler: textScaler,
        ),
        child: Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(builder: (_) => Center(child: child)),
          ],
        ),
      ),
    ),
  );
}

Widget _badge(
  _Host host, {
  bool dismissible = true,
  bool clearOnDismiss = true,
}) {
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => host.tapped++,
    child: SizedBox(
      width: 200,
      height: 200,
      child: Center(
        child: ValueListenableBuilder<int>(
          valueListenable: host.count,
          builder: (_, int count, __) => GooeyBadge(
            count: count,
            onDismissed: dismissible
                ? () {
                    host.dismissed++;
                    if (clearOnDismiss) host.count.value = 0;
                  }
                : null,
            child: const SizedBox(key: _child, width: 40, height: 40),
          ),
        ),
      ),
    ),
  );
}

/// The painters of the badge itself and, while dragging, of the overlay.
Iterable<BadgePainter> _painters(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint paint) => paint.painter)
    .whereType<BadgePainter>();

Iterable<String?> _texts(WidgetTester tester) => _painters(tester)
    .where((BadgePainter p) => p.frame.hasBody)
    .map((BadgePainter p) => p.text);

/// Center of the badge: the top right corner of the child.
Offset _corner(WidgetTester tester) => tester.getTopRight(find.byKey(_child));

Future<void> _dragBadge(WidgetTester tester, Offset by) async {
  final TestGesture gesture = await tester.startGesture(_corner(tester));
  await tester.pump();
  await gesture.moveBy(by / 2);
  await gesture.moveBy(by / 2);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the count, capped at maxCount', (tester) async {
    final host = _Host(ValueNotifier<int>(5));
    await tester.pumpWidget(_app(_badge(host)));
    expect(_texts(tester), <String>['5']);

    host.count.value = 120;
    await tester.pumpAndSettle();
    expect(_texts(tester), <String>['99+']);
    expect(_painters(tester).single.bodySize.width, greaterThan(20));
  });

  testWidgets('does not change the size of its child', (tester) async {
    final host = _Host(ValueNotifier<int>(120));
    await tester.pumpWidget(_app(_badge(host)));
    expect(tester.getSize(find.byType(GooeyBadge)), const Size(40, 40));
  });

  testWidgets('is hidden at zero and animates in and out', (tester) async {
    final host = _Host(ValueNotifier<int>(0));
    await tester.pumpWidget(_app(_badge(host)));
    expect(_texts(tester), isEmpty);

    for (final count in <int>[1, 4, 2, 0]) {
      host.count.value = count;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      expect(tester.hasRunningAnimations, isFalse);
      expect(_texts(tester), count == 0 ? isEmpty : <String>['$count']);
    }
  });

  testWidgets('the number changes when the drops touch', (tester) async {
    final host = _Host(ValueNotifier<int>(1));
    await tester.pumpWidget(_app(_badge(host)));

    host.count.value = 2;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_texts(tester), <String>['1']);

    // A change that arrives meanwhile is not queued.
    host.count.value = 3;
    await tester.pump(const Duration(milliseconds: 250));
    expect(_texts(tester), <String>['3']);
    await tester.pumpAndSettle();
    expect(_texts(tester), <String>['3']);
  });

  testWidgets('a tap on the badge reaches the parent', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    await tester.tapAt(_corner(tester));
    await tester.pumpAndSettle();
    expect(host.tapped, 1);
    expect(host.dismissed, 0);
  });

  testWidgets('a short drag springs back', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    await _dragBadge(tester, const Offset(50, 0));
    expect(host.dismissed, 0);
    expect(_texts(tester), <String>['3']);
  });

  testWidgets('a long drag dismisses once', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    await _dragBadge(tester, const Offset(0, 150));
    expect(host.dismissed, 1);
    expect(host.tapped, 0);
    expect(_texts(tester), isEmpty);
  });

  testWidgets('comes back if the count stays', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host, clearOnDismiss: false)));
    await _dragBadge(tester, const Offset(0, 150));
    expect(host.dismissed, 1);
    expect(_texts(tester), <String>['3']);
  });

  testWidgets('the dragged badge is drawn in the overlay', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    final TestGesture gesture = await tester.startGesture(_corner(tester));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();

    final List<BadgePainter> painters = _painters(tester).toList();
    expect(painters, hasLength(2));
    expect(
      painters.map((p) => p.frame.body),
      contains(const Offset(40, 0)),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_painters(tester), hasLength(1));
  });

  testWidgets('can be grabbed outside the child', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    final TestGesture gesture = await tester.startGesture(
      _corner(tester) + const Offset(18, -18),
    );
    await gesture.moveBy(const Offset(0, 150));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(host.dismissed, 1);
  });

  testWidgets('without onDismissed it cannot be dragged', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host, dismissible: false)));
    await _dragBadge(tester, const Offset(0, 150));
    expect(_texts(tester), <String>['3']);
  });

  testWidgets('dragging it does not scroll a list', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(
      _app(
        ListView(
          controller: scroll,
          children: <Widget>[
            const SizedBox(height: 100),
            _badge(host),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final TestGesture gesture = await tester.startGesture(_corner(tester));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, -8));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(host.dismissed, 1);
  });

  testWidgets('keeps the state of its child', (tester) async {
    final host = _Host(ValueNotifier<int>(0));
    await tester.pumpWidget(_app(_badge(host)));
    final Element before = tester.element(find.byKey(_child));
    host.count.value = 2;
    await tester.pumpAndSettle();
    await _dragBadge(tester, const Offset(0, 150));
    expect(tester.element(find.byKey(_child)), same(before));
  });

  testWidgets('copes with a count of zero in mid drag', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    final TestGesture gesture = await tester.startGesture(_corner(tester));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();

    host.count.value = 0;
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(host.dismissed, 0);
    expect(_texts(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('can be removed in mid drag', (tester) async {
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));
    final TestGesture gesture = await tester.startGesture(_corner(tester));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();

    await tester.pumpWidget(_app(const SizedBox()));
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a standalone badge takes no space while hidden', (tester) async {
    final count = ValueNotifier<int>(0);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<int>(
          valueListenable: count,
          builder: (_, int value, __) => GooeyBadge(count: value),
        ),
      ),
    );
    Future<Size> size(int value) async {
      count.value = value;
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(GooeyBadge));
    }

    expect(await size(0), Size.zero);
    expect(await size(2), const Size(20, 20));
    expect(await size(0), Size.zero);
  });

  testWidgets('dot shows no number', (tester) async {
    await tester.pumpWidget(_app(const GooeyBadge.dot(isVisible: true)));
    expect(_texts(tester), <String?>[null]);
    expect(tester.getSize(find.byType(GooeyBadge)), const Size(10, 10));
  });

  testWidgets('mirrors in right-to-left layouts', (tester) async {
    Future<double> dx(TextDirection direction) async {
      await tester.pumpWidget(
        _app(
          const GooeyBadge(
            count: 1,
            offset: Offset(5, 0),
            child: SizedBox(key: _child, width: 40, height: 40),
          ),
          direction: direction,
        ),
      );
      final Finder paint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BadgePainter,
      );
      return tester.getCenter(paint).dx -
          tester.getCenter(find.byKey(_child)).dx;
    }

    expect(await dx(TextDirection.ltr), 25);
    expect(await dx(TextDirection.rtl), -25);
  });

  testWidgets('grows with the text scale', (tester) async {
    await tester.pumpWidget(
      _app(const GooeyBadge(count: 8), textScaler: const TextScaler.linear(2)),
    );
    expect(tester.getSize(find.byType(GooeyBadge)).height, greaterThan(20));
  });

  testWidgets('fades with reduced motion', (tester) async {
    final host = _Host(ValueNotifier<int>(0));
    await tester.pumpWidget(_app(_badge(host), reducedMotion: true));
    host.count.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_painters(tester).single.frame.scale, const Offset(1, 1));
    expect(_painters(tester).single.frame.opacity, lessThan(1));
    await tester.pumpAndSettle();

    await _dragBadge(tester, const Offset(50, 0));
    expect(_painters(tester).single.frame.body, Offset.zero);
  });

  testWidgets('speaks the count and can be dismissed by a screen reader',
      (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final host = _Host(ValueNotifier<int>(3));
    await tester.pumpWidget(_app(_badge(host)));

    final Finder badge = find.bySemanticsLabel(RegExp('3 notifications'));
    expect(badge, findsOneWidget);
    expect(
      tester.getSemantics(badge),
      matchesSemantics(
        label: '3 notifications',
        hasTapAction: true,
        customActions: <CustomSemanticsAction>[
          const CustomSemanticsAction(label: 'Dismiss notifications'),
        ],
      ),
    );
    final int action = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Dismiss notifications'),
    );
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(badge).id,
        arguments: action,
      ),
    );
    await tester.pumpAndSettle();
    expect(host.dismissed, 1);
    expect(badge, findsNothing);
    handle.dispose();
  });

  testWidgets('takes its style from GooeyBadgeTheme', (tester) async {
    await tester.pumpWidget(
      _app(
        const GooeyBadgeTheme(
          data: GooeyBadgeStyle(size: 30),
          child: GooeyBadge(count: 1),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GooeyBadge)), const Size(30, 30));
  });

  test('styles compare by value and interpolate', () {
    const a = GooeyBadgeStyle();
    final b = a.copyWith(size: 30);
    expect(a.copyWith(), a);
    expect(a.copyWith().hashCode, a.hashCode);
    expect(b, isNot(a));
    expect(GooeyBadgeStyle.lerp(a, b, 0.5).size, 25);
  });
}
