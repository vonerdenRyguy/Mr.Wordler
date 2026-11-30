// spec-19: what the whole family shares about the top of the planet: whether
// the clouds have opened, which panes of the Great Lantern are lit, and
// whether it shines. Saved on the server as families/{fid}/planet/state and
// changed only in transactions; nothing in it ever goes back.

/// For a phone check of the Cloud Cap and the Lantern:
/// `flutter build apk --debug --dart-define=CLOUDS_TEST=open`. The clouds are
/// open and panes light on this phone only; the family on the server, and its
/// coins, are left as they are.
const bool kCloudsTestOpen = String.fromEnvironment('CLOUDS_TEST') == 'open';

/// A lit pane: the light word, who laid it, and when.
class LitPane {
  const LitPane({required this.word, required this.by, this.run = -1, this.at = 0});

  /// Which word on the board it was, so it never lights a second pane.
  final int run;

  final String word;

  /// Whose word lit it: the pane's owner, or someone lighting it for them.
  final String by;
  final int at;

  Map<String, Object?> toData() => {'word': word, 'by': by, 'run': run, 'at': at};
}

class PlanetState {
  const PlanetState({
    this.wallOpen = false,
    this.openedAt = 0,
    this.openedBy,
    this.openedWord,
    this.panes = const {},
    this.lanternLit = false,
    this.lastPane,
  });

  /// The Cloud Cap is open, for good.
  final bool wallOpen;
  final int openedAt;

  /// Whose word joined the last two villages, and the word.
  final String? openedBy;
  final String? openedWord;

  /// Pane owner's uid -> how it was lit.
  final Map<String, LitPane> panes;

  /// Every pane has glowed and the Lantern shines.
  final bool lanternLit;

  /// The pane the latest change lit (the server's rules check it).
  final String? lastPane;

  /// The clouds open now (nothing changes if they already have).
  PlanetState opened({String? by, String? word, required int at}) => wallOpen
      ? this
      : PlanetState(
          wallOpen: true,
          openedAt: at,
          openedBy: by,
          openedWord: word,
          panes: panes,
          lanternLit: lanternLit,
          lastPane: lastPane,
        );

  PlanetState copyWith({Map<String, LitPane>? panes, bool? lanternLit, String? lastPane}) => PlanetState(
        wallOpen: wallOpen,
        openedAt: openedAt,
        openedBy: openedBy,
        openedWord: openedWord,
        panes: panes ?? this.panes,
        lanternLit: lanternLit ?? this.lanternLit,
        lastPane: lastPane ?? this.lastPane,
      );

  Map<String, Object?> toData() => {
        'wallOpen': wallOpen,
        'openedAt': openedAt,
        if (openedBy != null) 'openedBy': openedBy,
        if (openedWord != null) 'openedWord': openedWord,
        'panes': {for (final e in panes.entries) e.key: e.value.toData()},
        'lanternLit': lanternLit,
        if (lastPane != null) 'lastPane': lastPane,
      };

  static PlanetState fromData(Map<String, Object?>? d) {
    if (d == null) return const PlanetState();
    return PlanetState(
      wallOpen: d['wallOpen'] == true,
      openedAt: (d['openedAt'] as num?)?.toInt() ?? 0,
      openedBy: d['openedBy'] as String?,
      openedWord: d['openedWord'] as String?,
      panes: {
        for (final e in (d['panes'] as Map? ?? const {}).entries)
          if (e.value case final Map pane when pane['word'] is String && pane['by'] is String)
            e.key as String: LitPane(
                word: pane['word'] as String,
                by: pane['by'] as String,
                run: (pane['run'] as num?)?.toInt() ?? -1,
                at: (pane['at'] as num?)?.toInt() ?? 0),
      },
      lanternLit: d['lanternLit'] == true,
      lastPane: d['lastPane'] as String?,
    );
  }
}
