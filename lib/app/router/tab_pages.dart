import 'package:material_ui/material_ui.dart';

/// The tabs side by side, which follow a finger that moves sideways. Which one
/// is open is decided outside.
class TabPages extends StatefulWidget {
  const new({
    required this.current,
    required this.onSwiped,
    required this.children,
    super.key,
  });

  /// The tab that is open.
  final int current;

  /// Called with a tab once a swipe has brought in more than half of it.
  final ValueChanged<int> onSwiped;

  /// Every tab, in order.
  final List<Widget> children;

  @override
  State<TabPages> createState() => _TabPagesState();
}

class _TabPagesState extends State<TabPages> {
  late final _pages = PageController(
    initialPage: widget.current,
    keepPage: false,
  );

  /// Whether the open tab has been drawn. Only then are the ones beside it
  /// built, so that they do not hold it up.
  bool _isDrawn = false;

  /// The tab that was last told of, until it is open.
  int? _told;

  @override
  void initState() {
    super.initState();
    // The app may hold back the frame in which this is built, so the next one
    // is the first that is sure to be drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) setState(() => _isDrawn = true);
        })
        ..ensureVisualUpdate();
    });
  }

  @override
  void didUpdateWidget(TabPages old) {
    super.didUpdateWidget(old);
    if (widget.current == old.current) return;
    final isOwn = widget.current == _told;
    _told = null;
    if (_pages.page?.round() == widget.current) return;
    if (isOwn) {
      // The finger has gone back meanwhile. A jump would tear the page from it.
      _tellAfterFrame();
    } else {
      _pages.jumpToPage(widget.current);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// By the end of the frame a tab that was tapped during the swipe has been
  /// opened, and the swipe must not undo that.
  void _tellAfterFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final page = _pages.page!.round();
    if (page == widget.current || page == _told) return;
    _told = page;
    widget.onSwiped(page);
  });

  @override
  Widget build(BuildContext context) => PageView(
    controller: _pages,
    // Keeps the tabs beside the open one ready.
    allowImplicitScrolling: _isDrawn,
    physics: MediaQuery.disableAnimationsOf(context)
        ? const _StillPagePhysics()
        : null,
    onPageChanged: (_) => _tellAfterFrame(),
    children: [
      for (final (i, child) in widget.children.indexed)
        _Tab(isOpen: i == widget.current, child: child),
    ],
  );
}

/// Stays as it was while other tabs are open. Until it is open again it does
/// not move, take the focus or reach a screen reader.
class _Tab extends StatefulWidget {
  const new({required this.isOpen, required this.child});

  final bool isOpen;
  final Widget child;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isHidden = !widget.isOpen;
    return ExcludeSemantics(
      excluding: isHidden,
      child: ExcludeFocus(
        excluding: isHidden,
        child: TickerMode(enabled: widget.isOpen, child: widget.child),
      ),
    );
  }
}

/// Puts a page in its place at once when the finger lets go.
class _StillPagePhysics extends PageScrollPhysics {
  const new({super.parent});

  @override
  _StillPagePhysics applyTo(ScrollPhysics? ancestor) =>
      _StillPagePhysics(parent: buildParent(ancestor));

  // So stiff that it arrives within a frame.
  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: 1, stiffness: 100000000);
}
