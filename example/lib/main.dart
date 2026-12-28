import 'package:gooey_badge/gooey_badge.dart';
import 'package:gooey_nav_bar/gooey_nav_bar.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const ExampleApp());

const Color _background = Color(0xFF3B2A72);

/// Demo application for `gooey_badge`.
class ExampleApp extends StatelessWidget {
  /// Creates the app.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'gooey_badge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: _background,
      ),
      home: const DemoPage(),
    );
  }
}

/// A chat of the demo list.
class Chat {
  /// Creates a chat.
  Chat(this.name, this.message, this.unread);

  /// Who it is with.
  final String name;

  /// Last message.
  final String message;

  /// Messages still unread.
  int unread;
}

/// Holds the counts shared by the pages and the navigation bar.
class DemoPage extends StatefulWidget {
  /// Creates the page.
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  int _index = 0;
  int _count = 3;
  bool _news = true;
  int _next = 0;

  final List<Chat> _chats = <Chat>[
    Chat('Lucía', 'See you at eight?', 2),
    Chat('Design team', 'New mockups are up', 12),
    Chat('Mateo', 'Sent you the photos', 1),
    Chat('Release channel', 'Build 241 passed', 128),
    Chat('Camila', 'Thanks!', 0),
    // Read chats, so that the list scrolls.
    Chat('Nicolás', 'Call me when you can', 0),
    Chat('Family', 'Dinner on Sunday?', 0),
    Chat('Sofía', 'Got it', 0),
    Chat('Support', 'Your ticket is closed', 0),
    Chat('Book club', 'Chapter nine next', 0),
    Chat('Diego', 'On my way', 0),
    Chat('Valentina', 'Saved you a seat', 0),
    Chat('Running group', 'Saturday, same place', 0),
  ];

  int get _unread => _chats.fold(0, (int sum, Chat chat) => sum + chat.unread);

  void _newMessage() {
    setState(() => _chats[_next++ % _chats.length].unread++);
  }

  void _readAll() {
    setState(() {
      for (final Chat chat in _chats) {
        chat.unread = 0;
      }
      _count = 0;
      _news = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final int unread = _unread;

    return Scaffold(
      // Shows the page behind the notch of the bar.
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: _index == 0
            ? Playground(
                count: _count,
                onCountChanged: (int count) => setState(() => _count = count),
              )
            : ChatList(
                chats: _chats,
                onRead: (Chat chat) => setState(() => chat.unread = 0),
              ),
      ),
      bottomNavigationBar: GooeyNavBar(
        currentIndex: _index,
        onItemTap: (int index) => setState(() {
          _index = index;
          if (index == 0) _news = false;
        }),
        items: <GooeyNavItem>[
          GooeyNavItem(
            icon: Icons.tune,
            label: _news ? 'Playground, new' : 'Playground',
            iconBuilder: (_, Widget icon) => GooeyBadge.dot(
              key: const ValueKey<String>('nav-news'),
              isVisible: _news,
              child: icon,
            ),
          ),
          GooeyNavItem(
            icon: Icons.chat_bubble_outline,
            activeIcon: Icons.chat_bubble,
            label: unread == 0 ? 'Chats' : 'Chats, $unread unread',
            iconBuilder: (_, Widget icon) => GooeyBadge(
              key: const ValueKey<String>('nav-chats'),
              count: unread,
              onDismissed: _readAll,
              style: const GooeyBadgeStyle(borderColor: Color(0xFF58429C)),
              child: icon,
            ),
          ),
        ],
        actions: <GooeyNavAction>[
          GooeyNavAction(
            icon: Icons.add_comment_outlined,
            label: 'New message',
            onPressed: _newMessage,
          ),
          GooeyNavAction(
            icon: Icons.done_all,
            label: 'Read all',
            onPressed: _readAll,
          ),
        ],
      ),
    );
  }
}

/// Changes a count and the look of a badge.
class Playground extends StatefulWidget {
  /// Creates the page.
  const Playground({
    super.key,
    required this.count,
    required this.onCountChanged,
  });

  /// The count shown by the big badge.
  final int count;

  /// Called to change [count].
  final ValueChanged<int> onCountChanged;

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  static const Map<String, Color> _colors = <String, Color>{
    'Pink': Color(0xFFD6246E),
    'Teal': Color(0xFF00796B),
    'Blue': Color(0xFF1565C0),
  };

  String _color = 'Pink';
  double _gooeyness = 0.5;
  double _distance = 80;

  @override
  Widget build(BuildContext context) {
    final int count = widget.count;
    final Color color = _colors[_color]!;
    final style = GooeyBadgeStyle(
      color: color,
      glowColor: color.withValues(alpha: 0.4),
      borderColor: _background,
      size: 30,
      textStyle: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      gooeyness: _gooeyness,
      detachDistance: _distance,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 140),
      children: <Widget>[
        const Text('gooey_badge', style: TextStyle(fontSize: 32)),
        const Text('Drag the bubble to tear it off.'),
        SizedBox(
          height: 180,
          child: Center(
            child: GooeyBadge(
              key: const ValueKey<String>('big'),
              count: count,
              style: style,
              onDismissed: () => widget.onCountChanged(0),
              child: const Icon(Icons.mail_outline, size: 96),
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.tonal(
              onPressed: () => widget.onCountChanged(count + 1),
              child: const Text('+1'),
            ),
            FilledButton.tonal(
              onPressed: count > 0
                  ? () => widget.onCountChanged(count - 1)
                  : null,
              child: const Text('-1'),
            ),
            FilledButton.tonal(
              onPressed: () => widget.onCountChanged(count + 50),
              child: const Text('+50'),
            ),
            FilledButton.tonal(
              onPressed: () => widget.onCountChanged(0),
              child: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: <Widget>[
            for (final String name in _colors.keys)
              ChoiceChip(
                label: Text(name),
                selected: name == _color,
                onSelected: (_) => setState(() => _color = name),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Gooeyness: ${_gooeyness.toStringAsFixed(2)}'),
        Slider(
          value: _gooeyness,
          onChanged: (double v) => setState(() => _gooeyness = v),
        ),
        Text('Detach distance: ${_distance.round()}'),
        Slider(
          value: _distance,
          min: 40,
          max: 160,
          onChanged: (double v) => setState(() => _distance = v),
        ),
      ],
    );
  }
}

/// Standalone badges in a scrolling list.
class ChatList extends StatelessWidget {
  /// Creates the list.
  const ChatList({super.key, required this.chats, required this.onRead});

  /// What to show.
  final List<Chat> chats;

  /// Called when the badge of a chat is torn off.
  final ValueChanged<Chat> onRead;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 140),
      children: <Widget>[
        for (final Chat chat in chats)
          ListTile(
            leading: CircleAvatar(child: Text(chat.name[0])),
            title: Text(chat.name),
            subtitle: Text(chat.message),
            // Room for the touch target around the bubble.
            trailing: SizedBox.square(
              dimension: 48,
              child: Center(
                child: GooeyBadge(
                  key: ValueKey<String>(chat.name),
                  count: chat.unread,
                  style: const GooeyBadgeStyle(borderColor: _background),
                  onDismissed: () => onRead(chat),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
