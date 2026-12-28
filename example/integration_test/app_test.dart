import 'package:flutter_test/flutter_test.dart';
import 'package:gooey_badge/gooey_badge.dart';
import 'package:gooey_badge_example/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Finder badge(String key) => find.byKey(ValueKey<String>(key));

  // Waits for the animation and leaves it on screen for a moment.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  // Only the buttons of the bar.
  Finder button(String label) => find.byWidgetPredicate(
    (Widget w) =>
        w is Semantics &&
        (w.properties.button ?? false) &&
        w.properties.label == label,
  );

  // Drags from [from] in small steps, as a finger does.
  Future<void> drag(WidgetTester tester, Offset from, Offset by) async {
    final TestGesture gesture = await tester.startGesture(from);
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(by / 30);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await settle(tester);
  }

  int count(WidgetTester tester, String key) =>
      tester.widget<GooeyBadge>(badge(key)).count;

  testWidgets('the demo works end to end', (WidgetTester tester) async {
    await tester.pumpWidget(const ExampleApp());
    await settle(tester);

    // The count goes up, down and away.
    expect(count(tester, 'big'), 3);
    await tap(tester, find.text('+1'));
    expect(count(tester, 'big'), 4);
    await tap(tester, find.text('-1'));
    expect(count(tester, 'big'), 3);
    await tap(tester, find.text('Clear'));
    expect(count(tester, 'big'), 0);
    await tap(tester, find.text('+50'));

    // The big bubble sits on the corner of its icon.
    Offset corner() => tester.getTopRight(find.byIcon(Icons.mail_outline));
    await drag(tester, corner(), const Offset(-30, 30));
    expect(count(tester, 'big'), 50);
    await drag(tester, corner(), const Offset(-120, 120));
    expect(count(tester, 'big'), 0);

    // Chats: a drag along the list moves the bubble, not the list.
    await tap(tester, button('Chats, 143 unread'));
    ScrollPosition list() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    // First make sure that the list does scroll.
    await drag(
      tester,
      tester.getCenter(find.text('Camila')),
      const Offset(0, -100),
    );
    expect(list().pixels, greaterThan(0));
    list().jumpTo(0);
    await settle(tester);

    await drag(tester, tester.getCenter(badge('Lucía')), const Offset(0, -40));
    expect(count(tester, 'Lucía'), 2);
    expect(list().pixels, 0);
    await drag(
      tester,
      tester.getCenter(badge('Design team')),
      const Offset(-150, -100),
    );
    expect(count(tester, 'Design team'), 0);
    expect(list().pixels, 0);

    // New messages reach the bar.
    await tap(tester, button('Open actions'));
    await tap(tester, button('New message'));
    expect(count(tester, 'nav-chats'), 132);

    // Tearing the badge off the bar reads everything.
    await drag(
      tester,
      tester.getTopRight(
        find.descendant(of: badge('nav-chats'), matching: find.byType(Icon)),
      ),
      const Offset(0, -140),
    );
    expect(count(tester, 'nav-chats'), 0);
    expect(count(tester, 'Release channel'), 0);
    expect(button('Chats'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
