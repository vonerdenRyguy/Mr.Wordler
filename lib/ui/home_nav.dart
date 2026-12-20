import 'package:flutter/material.dart';

import '../game/letter_tile.dart';
import 'chunky_button.dart';
import 'tokens.dart';

// Home's way around (spec-11): page dots, a slim tab bar, Mr. W's tip and
// the first-time "swipe to look around" card.

class HomeTabInfo {
  const HomeTabInfo(this.label, this.icon, {this.badge = 0, this.alert = false});

  final String label;
  final IconData icon;

  /// A red number on the tab; 0 shows none.
  final int badge;

  /// A red "!": something new to do there today.
  final bool alert;
}

/// Small dots above the tab bar: which page you're on.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: i == index ? 22 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == index ? WColors.ink : WColors.boardBed,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

/// A slim bar of tabs, each a picture and a word. Swiping is the main way
/// around; the tabs are for anyone who'd rather tap.
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({super.key, required this.tabs, required this.index, required this.onTap});

  final List<HomeTabInfo> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WColors.soil,
        border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (int i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _Tab(info: tabs[i], selected: i == index, onTap: () => onTap(i))),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.info, required this.selected, required this.onTap});

  final HomeTabInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? WColors.ink : WColors.tile;
    return Semantics(
      button: true,
      selected: selected,
      label: '${info.label}${info.badge > 0 ? ', ${info.badge} new' : ''}${info.alert ? ', something to play' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? WColors.sun : WColors.soilDeep,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected ? wLip(WSize.lipSmall) : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(info.icon, size: 20, color: fg),
                  const SizedBox(width: 6),
                  Text(info.label, style: WText.buttonSmall.copyWith(color: fg)),
                ]),
              ),
            ),
            if (info.badge > 0 || info.alert)
              Positioned(
                top: -8,
                right: -4,
                child: AlertBadge(
                  info.badge == 0
                      ? '!'
                      : info.badge > 9
                          ? '9+'
                          : '${info.badge}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Mr. W: a tilted W tile, the face of the app's tips.
class MrW extends StatelessWidget {
  const MrW({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -0.1,
        child: Container(
          width: size,
          height: size * 1.1,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: WColors.sun,
            border: Border.all(color: WColors.ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text('W',
              key: const ValueKey('mr-w'),
              textScaler: TextScaler.noScaling,
              style: WText.button.copyWith(fontSize: size * 0.6, color: WColors.ink)),
        ),
      ),
    );
  }
}

/// The one look every Mr. W tip has: white, ink edge, a small lip.
BoxDecoration mrWBoxDecoration() => BoxDecoration(
      color: WColors.white,
      border: Border.all(color: WColors.ink, width: WSize.outline),
      borderRadius: BorderRadius.circular(18),
      boxShadow: wLip(WSize.lipSmall),
    );

/// A one-line note from Mr. W that stays on screen while it holds (the gold
/// star in the village), in the same look as [TipBar].
class MrWNote extends StatelessWidget {
  const MrWNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Tip: $text',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: mrWBoxDecoration(),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const MrW(size: 30),
          const SizedBox(width: 8),
          Flexible(
            child: ExcludeSemantics(
              child: Text(text, style: WText.bodyBold.copyWith(fontSize: 16, color: WColors.ink)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One short tip from Mr. W, with an X to hide it.
class TipBar extends StatelessWidget {
  const TipBar({super.key, required this.text, required this.onHide});

  final String text;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Tip: $text',
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: mrWBoxDecoration(),
        child: Row(children: [
          const MrW(),
          const SizedBox(width: 10),
          Expanded(child: ExcludeSemantics(child: Text(text, style: WText.body.copyWith(fontSize: 15)))),
          IconButton(
            tooltip: 'Hide tip',
            onPressed: onHide,
            icon: const Icon(Icons.close, color: WColors.muted),
          ),
        ]),
      ),
    );
  }
}

/// The first-time welcome: five short pages (swipe or Next) on how the game
/// works, ending with how Home's pages are laid out. Replayable from
/// Settings > How to play.
class HomeIntroCard extends StatefulWidget {
  const HomeIntroCard({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<HomeIntroCard> createState() => _HomeIntroCardState();
}

class _WelcomePage {
  const _WelcomePage(this.title, this.tiles, this.text);

  final String title;

  /// Letters drawn as tiles under the title ('' for none).
  final String tiles;
  final String text;
}

const _welcomePages = [
  _WelcomePage('Welcome to Mr. Wordler!', 'WORDLER',
      'Spell words, build a village and explore a whole planet. Play on your own or with your family.'),
  _WelcomePage('Make words', 'CAT',
      'Drag letters from your rack onto the board. Words go across or down, every word must be real, and each one must touch another.'),
  _WelcomePage('Building words', 'DOCK',
      'Some words grow a building: HUT, DOCK, MILL, GARDEN and more. Each one builds in its own region. In your village, the mountain chip counts what you have built, like 1/29 built.'),
  _WelcomePage('Buildings have jobs', 'MILL',
      'Some buildings have a word job each day: the GARDEN grows words, the MILL joins two words, the DOCK finds rhymes. Help for coins and hearts. The Journey lists them all.'),
  _WelcomePage('Villagers', 'FRIEND',
      'Little people wait out in the fog. Reach one with a word and they move in. The people chip counts who you have found, like 1/20 friends.'),
  _WelcomePage('Explore', 'FOG',
      'Words clear the fog. Each new region asks for longer words and has its own buildings. The Journey shows where you are going next.'),
  _WelcomePage('Come back every day', 'DAILY',
      'Play the Daily puzzle, the Letter Fair games and your family\'s word. Everything earns coins for Mr. W\'s Shop.'),
];

class _HomeIntroCardState extends State<HomeIntroCard> {
  final _controller = PageController();
  int _page = 0;

  static final _lastPage = _welcomePages.length; // the pages, then the tab guide

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= _lastPage) {
      widget.onDone();
      return;
    }
    _controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Widget _line(IconData icon, String name, String what) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: WColors.sun,
              shape: BoxShape.circle,
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            ),
            child: Icon(icon, size: 18, color: WColors.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(style: WText.body, children: [
              TextSpan(text: name, style: WText.bodyBold),
              TextSpan(text: ': $what'),
            ])),
          ),
        ]),
      );

  Widget _storyPage(_WelcomePage p) => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const MrW(size: 44),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(p.title, textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28)),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [for (final l in p.tiles.split('')) SizedBox(width: 36, height: 36, child: LetterTile(letter: l))],
            ),
          ),
          const SizedBox(height: 12),
          Text(p.text, textAlign: TextAlign.center, style: WText.body),
        ]),
      );

  Widget _guidePage() => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.swipe, size: 48, color: WColors.ink),
            SizedBox(width: 10),
            MrW(size: 44),
          ]),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            child: Text('Swipe to look around', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28)),
          ),
          const SizedBox(height: 10),
          _line(Icons.person, 'Me', 'your level, words, coins and Shop'),
          _line(Icons.home, 'Play', 'your village and games (you start here)'),
          _line(Icons.groups, 'Family', 'play together and see each other\'s progress'),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final last = _page >= _lastPage;
    return Material(
      color: WColors.ink.withOpacity(0.55),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: WColors.card,
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: BorderRadius.circular(WSize.radiusHero),
                boxShadow: wLip(WSize.lipHero),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.5,
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [for (final p in _welcomePages) _storyPage(p), _guidePage()],
                  ),
                ),
                const SizedBox(height: 8),
                PageDots(count: _lastPage + 1, index: _page),
                const SizedBox(height: 10),
                ChunkyButton(label: last ? 'Got it' : 'Next', expand: true, size: ChunkySize.big, onPressed: _next),
                if (!last)
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text('Skip', style: WText.body.copyWith(color: WColors.muted)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small red badge of the tabs ("!" or a count). Also pinned to the
/// thing it points at, so the "!" on Me matches the Daily puzzle's.
class AlertBadge extends StatelessWidget {
  const AlertBadge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: WColors.brick,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: WText.buttonSmall.copyWith(fontSize: 13, color: WColors.white),
      ),
    );
  }
}
