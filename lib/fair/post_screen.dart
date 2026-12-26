import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/players_screens.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../dictionary/definition_service.dart';
import 'fair_controller.dart';
import 'fair_homes.dart';
import 'picture_post.dart';
import 'skelter_screen.dart' show SkelterTile;
import '../ui/loading_screen.dart';

// Picture Post (spec-30 LF7-LF8): pick one or two pictures as a clue for a word
// and send them; the other player taps letters to spell it. No timer, nothing
// typed, nothing lost. Every picture has a plain name for a screen reader.

/// Where the pictures are.
String postPicturePath(String id) => 'assets/fair/pictures/$id.png';

class PostScreen extends ConsumerStatefulWidget {
  /// Opens [postId], or starts a new round for [partnerId] (a player id, a uid,
  /// or [kPostMrW]).
  const PostScreen({super.key, this.postId, this.partnerId});
  final String? postId;
  final String? partnerId;

  @override
  ConsumerState<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends ConsumerState<PostScreen> {
  PostData? _data;
  bool Function(String)? _isWord;
  String? _postId;
  Post? _last; // kept so a result still shows after a post with Mr. W is let go
  final List<String> _sel = [];
  final List<int> _typed = []; // tile indexes, in order (after a hinted first letter)
  String? _message;
  bool _good = false;
  bool _thinking = false;
  bool _collecting = false;
  int _coins = 0;
  bool _paid = false;
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    _postId = widget.postId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await ref.read(fairProvider.notifier).ready;
    await ref.read(settingsProvider.notifier).ready;
    final data = await ref.read(postDataProvider.future);
    final isWord = await ref.read(postIsWordProvider.future);
    if (!mounted) return;
    _data = data;
    _isWord = isWord;
    if (_postId == null && widget.partnerId != null) await _startRound(widget.partnerId!);
    if (mounted) setState(() {});
  }

  Future<void> _startRound(String partner, {Set<String> skip = const {}}) async {
    final table = ref.read(postTableProvider);
    final existing = table.draft(partner);
    if (existing != null) {
      _postId = existing.id;
      return;
    }
    final actions = ref.read(postActionsProvider);
    final level = await actions.levelOf(partner);
    final fresh = newRound(_data!,
        id: actions.newId(table.me, partner),
        from: table.me,
        to: partner,
        spellerLevel: level,
        rng: _rng,
        skip: skip);
    await actions.save(fresh);
    _postId = fresh.id;
  }

  bool get _reduce => ref.read(settingsProvider).reduceMotion;

  // --- choosing ---

  void _togglePicture(String id) {
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      if (_sel.contains(id)) {
        _sel.remove(id);
      } else if (_sel.length < kPostMaxSent) {
        _sel.add(id);
      }
    });
  }

  Future<void> _anotherWord(Post post) async {
    final level = await ref.read(postActionsProvider).levelOf(post.to);
    final next = anotherWord(_data!, post, level, _rng);
    if (next == null) return;
    await ref.read(postActionsProvider).save(next);
    if (!mounted) return;
    playSfx(context, Sfx.tap);
    setState(() => _sel.clear());
  }

  Future<void> _send(Post post) async {
    final sent = send(post, _sel);
    if (sent == null) return;
    await ref.read(postActionsProvider).save(sent);
    if (!mounted) return;
    playSfx(context, Sfx.word);
    HapticFeedback.mediumImpact();
    setState(() => _sel.clear());
  }

  // --- Mr. W spells what you sent ---

  void _maybeMrWSpell(PostTable table, Post post) {
    if (post.to != kPostMrW || !post.isSent || post.done || _thinking) return;
    _thinking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(Duration(milliseconds: _reduce ? 200 : 900));
      if (!mounted) return;
      final cur = ref.read(postTableProvider).byId(post.id);
      if (cur != null && !cur.done) {
        await ref.read(postActionsProvider).save(mrWSpell(_data!, cur, _isWord!, _rng));
      }
      if (!mounted) return;
      playSfx(context, Sfx.word);
      setState(() => _thinking = false);
    });
  }

  // --- Mr. W helps a quiet partner (online) ---

  bool _canAskMrW(PostTable table, Post post) {
    if (table.mode != PostMode.online || post.from != table.me || post.done) return false;
    final online = ref.read(familyOnlineProvider);
    final there = online.posts.where((p) => p.id == post.id).firstOrNull;
    return there != null &&
        there.mrWCanHelp(table.me, DateTime.now(), partnerInFamily: online.family?.member(post.to) != null);
  }

  Future<void> _mrWHelps(Post post) async {
    if (_thinking) return;
    _thinking = true;
    await Future<void>.delayed(Duration(milliseconds: _reduce ? 200 : 900));
    if (!mounted) return;
    final cur = ref.read(postTableProvider).byId(post.id);
    if (cur != null && !cur.done) {
      await ref.read(postActionsProvider).save(mrWSpell(_data!, cur, _isWord!, _rng));
    }
    if (!mounted) return;
    playSfx(context, Sfx.word);
    setState(() => _thinking = false);
  }

  // --- spelling ---

  int? _lockedIndex(Post post) {
    if (!post.hintUsed) return null;
    final c = post.word[post.hintIndex];
    final i = post.letters.indexOf(c);
    return i < 0 ? null : i;
  }

  String _typedWord(Post post) =>
      (post.hintUsed ? post.word[post.hintIndex] : '') + _typed.map((i) => post.letters[i]).join();

  int _freeSlots(Post post) => post.word.length - (post.hintUsed ? 1 : 0);

  void _tapTile(Post post, int i) {
    if (_typed.contains(i) || i == _lockedIndex(post) || _typed.length >= _freeSlots(post)) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      _typed.add(i);
      _message = null;
    });
  }

  void _tapSlot(Post post, int at) {
    final k = at - (post.hintUsed ? 1 : 0);
    if (k < 0 || k >= _typed.length) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      _typed.removeAt(k);
      _message = null;
    });
  }

  Future<void> _check(Post post, String senderName) async {
    final guess = _typedWord(post);
    final r = check(post, guess, _isWord!);
    switch (r.kind) {
      case PostCheckKind.closed:
        return;
      case PostCheckKind.notAWord:
        HapticFeedback.mediumImpact();
        setState(() {
          _good = false;
          _message = "That isn't a word we know.";
        });
      case PostCheckKind.wrong:
        await ref.read(postActionsProvider).save(r.post);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() {
          _typed.clear();
          _good = false;
          _message = r.post.done
              ? null
              : "$guess is a word, but not $senderName's. ${r.post.triesLeft} ${r.post.triesLeft == 1 ? 'try' : 'tries'} left.";
        });
      case PostCheckKind.right:
        await ref.read(postActionsProvider).save(r.post);
        if (!mounted) return;
        playSfx(context, Sfx.reward);
        HapticFeedback.heavyImpact();
        setState(() {
          _typed.clear();
          _message = null;
        });
    }
  }

  Future<void> _hint(Post post) async {
    final next = hint(post);
    if (next == null) return;
    await ref.read(postActionsProvider).save(next);
    if (!mounted) return;
    playSfx(context, Sfx.tap);
    // spec-44 B: with the House built, the Hint also says what the word means.
    final meaning = hasFairHome(ref, FairGame.post)
        ? await ref.read(definitionServiceProvider).getDefinition(post.word)
        : null;
    if (!mounted) return;
    setState(() {
      _typed.clear();
      _good = true;
      _message = 'The first letter is in place. One star less.${meaning == null ? '' : ' It means: $meaning'}';
    });
  }

  // --- the result ---

  Future<void> _collect(Post post) async {
    if (_collecting || _paid) return;
    _collecting = true;
    unawaited(recordFairPlay(FairGame.post));
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = await ref.read(postActionsProvider).collect(post, now: DateTime.now());
    // Paid before the page says so.
    if (coins > 0) portfolio.addPlayReward(coins);
    if (!mounted) return;
    if (coins > 0) playSfx(context, Sfx.coin);
    setState(() {
      _coins = coins;
      _paid = true;
    });
  }

  Future<void> _sendBack(Post done, String partner) async {
    await _startRound(partner, skip: {done.word});
    if (!mounted) return;
    setState(() {
      _last = null;
      _sel.clear();
      _typed.clear();
      _message = null;
      _coins = 0;
      _paid = false;
      _collecting = false;
    });
  }

  // --- build ---

  @override
  Widget build(BuildContext context) {
    final table = ref.watch(postTableProvider);
    final fair = ref.watch(fairProvider);
    final found = _postId == null ? null : table.byId(_postId!);
    if (found != null) _last = found;
    final post = found ?? _last;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: SafeArea(
          child: Column(children: [
            _header(),
            Expanded(
              child: post == null || _data == null
                  ? const WordlerLoading()
                  : SingleChildScrollView(
                      key: const ValueKey('post-scroll'),
                      padding: const EdgeInsets.fromLTRB(WSize.gap3, 0, WSize.gap3, WSize.gap3),
                      child: _body(table, fair, post),
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding, vertical: WSize.gap1),
        child: Row(children: [
          ChunkyIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
          Expanded(
            child: Text('Picture Post', textAlign: TextAlign.center, maxLines: 1, style: WText.heading.copyWith(fontSize: 26)),
          ),
          const SizedBox(width: 48),
        ]),
      );

  Widget _body(PostTable table, FairData fair, Post post) {
    final me = table.me;
    if (post.done) {
      if (!_paid && !_collecting && !fair.claimed.contains(postClaimKey(post.id))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _collect(post);
        });
      }
      return _result(table, fair, post);
    }
    if (!post.isSent && post.from == me) return _choose(table, post);
    if (post.isSent && post.to == me) return _spell(table, post);
    _maybeMrWSpell(table, post);
    return _sentPage(table, post);
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: WSize.gap2, bottom: WSize.gap1),
        child: Text(text, textAlign: TextAlign.center, style: WText.heading),
      );

  Widget _pic(String id, double size, {bool selected = false, VoidCallback? onTap}) {
    final name = _data!.nameOf(id);
    final inner = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: WColors.card,
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        border: Border.all(color: selected ? WColors.sun : WColors.ink, width: selected ? 5 : WSize.outlineSmall),
        boxShadow: selected ? const [BoxShadow(color: WColors.sun, blurRadius: 8, spreadRadius: 1)] : null,
      ),
      child: Image.asset(postPicturePath(id), fit: BoxFit.contain, semanticLabel: name),
    );
    if (onTap == null) return inner;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(key: ValueKey('post-pic-$id'), onTap: onTap, child: inner),
    );
  }

  // --- LF7: choose the clue ---

  Widget _choose(PostTable table, Post post) {
    final to = table.nameOf(post.to);
    final entry = _data!.wordOf(post.word);
    final n = _sel.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title('Your word for $to:'),
      Text(post.word, key: const ValueKey('post-word'), textAlign: TextAlign.center, style: WText.title.copyWith(color: WColors.grass)),
      if (entry != null) Text(entry.meaning, textAlign: TextAlign.center, style: WText.body),
      const SizedBox(height: WSize.gap3),
      LayoutBuilder(builder: (context, c) {
        final size = min(120.0, (c.maxWidth - WSize.gap2 * 2) / 3);
        Widget row(List<String> ids) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < ids.length; i++) ...[
                if (i > 0) const SizedBox(width: WSize.gap2),
                _pic(ids[i], size, selected: _sel.contains(ids[i]), onTap: () => _togglePicture(ids[i])),
              ],
            ]);
        return Column(children: [
          row(post.offered.take(3).toList()),
          const SizedBox(height: WSize.gap2),
          row(post.offered.skip(3).toList()),
        ]);
      }),
      const SizedBox(height: WSize.gap3),
      Text('One picture: $kPostStarsOne stars if $to gets it. Two pictures: $kPostStarsTwo stars.',
          textAlign: TextAlign.center, style: WText.body),
      const SizedBox(height: WSize.gap3),
      ChunkyButton(
        key: const ValueKey('post-send'),
        label: n == 2 ? 'Send 2 pictures' : 'Send 1 picture',
        expand: true,
        onPressed: n == 0 ? null : () => _send(post),
      ),
      const SizedBox(height: WSize.gap2),
      ChunkyButton(
        key: const ValueKey('post-another'),
        label: post.swaps >= kPostSwaps ? 'No more new words' : 'Another word (${kPostSwaps - post.swaps} left)',
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: post.swaps >= kPostSwaps ? null : () => _anotherWord(post),
      ),
    ]);
  }

  // --- after sending ---

  Widget _sentPage(PostTable table, Post post) {
    final to = table.nameOf(post.to);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(post.to == kPostMrW ? 'Mr. W is spelling it...' : 'Your post is on its way to $to.'),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final id in post.sent) Padding(padding: const EdgeInsets.all(WSize.gap1), child: _pic(id, 130)),
      ]),
      const SizedBox(height: WSize.gap3),
      if (post.to == kPostMrW)
        const WordlerLoading()
      else ...[
        if (_canAskMrW(table, post)) ...[
          Text('${table.nameOf(post.to)} has been quiet for a while.', textAlign: TextAlign.center, style: WText.body),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(
            key: const ValueKey('post-mrw-helps'),
            label: 'Ask Mr. W to help',
            expand: true,
            onPressed: () => _mrWHelps(post),
          ),
          const SizedBox(height: WSize.gap2),
        ],
        if (table.mode == PostMode.phone && ref.read(playersProvider).byId(post.to) != null) ...[
          ChunkyButton(
            key: const ValueKey('post-pass'),
            label: 'Pass to $to',
            expand: true,
            onPressed: () {
              final player = ref.read(playersProvider).byId(post.to)!;
              Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: player)));
            },
          ),
          const SizedBox(height: WSize.gap2),
        ],
        ChunkyButton(
          key: const ValueKey('post-back-fair'),
          label: table.mode == PostMode.phone ? 'Later' : 'Back to the fair',
          kind: table.mode == PostMode.phone ? ChunkyKind.secondary : ChunkyKind.primary,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ]);
  }

  // --- LF8: spell what they sent ---

  Widget _spell(PostTable table, Post post) {
    final from = table.nameOf(post.from);
    final extras = post.letters.length - post.word.length;
    final locked = _lockedIndex(post);
    final typedWord = _typedWord(post);
    final full = typedWord.length == post.word.length;
    const numberWords = {2: 'Two', 4: 'Four', 6: 'Six'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title('$from sent you ${post.sent.length} ${post.sent.length == 1 ? 'picture' : 'pictures'}.'),
      Text('${post.word.length} letters.', textAlign: TextAlign.center, style: WText.body),
      const SizedBox(height: WSize.gap2),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final id in post.sent) Padding(padding: const EdgeInsets.all(WSize.gap1), child: _pic(id, post.sent.length == 1 ? 150 : 130)),
      ]),
      const SizedBox(height: WSize.gap2),
      Text('YOUR WORD', style: WText.label),
      const SizedBox(height: WSize.gap1),
      LayoutBuilder(builder: (context, c) {
        final size = min(48.0, (c.maxWidth - 6.0 * (post.word.length - 1)) / post.word.length);
        return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var k = 0; k < post.word.length; k++)
            Padding(
              padding: EdgeInsets.only(left: k == 0 ? 0 : 6),
              child: GestureDetector(
                key: ValueKey('post-slot-$k'),
                onTap: () => _tapSlot(post, k),
                child: k < typedWord.length
                    ? SkelterTile(letter: typedWord[k], size: size, matches: post.hintUsed && k == 0)
                    : Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          color: WColors.soilDeep,
                          borderRadius: BorderRadius.circular(size * 0.2),
                          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                        ),
                      ),
              ),
            ),
        ]);
      }),
      const SizedBox(height: WSize.gap3),
      Text('YOUR LETTERS', style: WText.label),
      const SizedBox(height: WSize.gap1),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
        for (var i = 0; i < post.letters.length; i++)
          if (!_typed.contains(i) && i != locked)
            GestureDetector(
              key: ValueKey('post-tile-$i'),
              onTap: () => _tapTile(post, i),
              child: SkelterTile(letter: post.letters[i], size: 44),
            )
          else
            const SizedBox(width: 44, height: 44),
      ]),
      if (extras > 0) ...[
        const SizedBox(height: WSize.gap2),
        Text('${numberWords[extras] ?? extras} of these are extra. The pictures tell you which word.',
            textAlign: TextAlign.center, style: WText.body),
      ],
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          heightFactor: 1,
          child: Text(_message ?? '',
              key: const ValueKey('post-message'),
              textAlign: TextAlign.center,
              style: WText.bodyBold.copyWith(color: _good ? WColors.grass : WColors.brick)),
        ),
      ),
      ChunkyButton(
        key: const ValueKey('post-check'),
        label: 'Check',
        expand: true,
        onPressed: full ? () => _check(post, from) : null,
      ),
      const SizedBox(height: WSize.gap2),
      ChunkyButton(
        key: const ValueKey('post-hint'),
        label: post.hintUsed ? 'Hint used' : 'Hint',
        icon: Icons.lightbulb,
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: post.hintUsed ? null : () => _hint(post),
      ),
    ]);
  }

  // --- the result ---

  Widget _result(PostTable table, FairData fair, Post post) {
    final meSpelled = post.to == table.me;
    final partner = meSpelled ? post.from : post.to;
    final name = table.nameOf(partner);
    final entry = _data!.wordOf(post.word);
    final pair = postPairId(table.me, partner);
    final total = fair.postStars[pair] ?? 0;
    final headline = post.spelled
        ? (meSpelled ? 'You spelled it!' : '$name spelled it!')
        : (meSpelled ? 'Next time!' : '$name will get it next time!');
    final line = post.spelled
        ? null
        : (meSpelled ? "$name's word was ${post.word}." : 'The word was ${post.word}.');
    final canSendBack = FairGame.post.isOpen && table.draft(partner) == null && table.outgoing(partner) == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(headline),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final id in post.sent) Padding(padding: const EdgeInsets.all(WSize.gap1), child: _pic(id, 110)),
      ]),
      const SizedBox(height: WSize.gap2),
      Text(post.word, key: const ValueKey('post-result-word'), textAlign: TextAlign.center, style: WText.title.copyWith(color: WColors.grass)),
      if (entry != null) Text(entry.meaning, textAlign: TextAlign.center, style: WText.body),
      if (line != null) Text(line, textAlign: TextAlign.center, style: WText.bodyBold),
      const SizedBox(height: WSize.gap2),
      if (post.spelled)
        Row(key: const ValueKey('post-stars'), mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 3; i++)
            Icon(i < post.stars ? Icons.star : Icons.star_border,
                size: 40, color: i < post.stars ? WColors.sun : WColors.muted, semanticLabel: i == 0 ? '${post.stars} stars' : null),
        ]),
      const SizedBox(height: WSize.gap1),
      if (_paid)
        ChunkyCard(
          color: WColors.sunTint,
          child: Column(children: [
            Text(_coins > 0 ? '+$_coins coins' : 'Just for fun today.',
                key: const ValueKey('post-coins'), textAlign: TextAlign.center, style: WText.bodyBold),
            if (total > 0) Text('You and $name: $total ${total == 1 ? 'star' : 'stars'}', textAlign: TextAlign.center, style: WText.body),
          ]),
        ),
      const SizedBox(height: WSize.gap3),
      if (canSendBack) ...[
        ChunkyButton(
          key: const ValueKey('post-send-back'),
          label: 'Send one back',
          expand: true,
          onPressed: _paid ? () => _sendBack(post, partner) : null,
        ),
        const SizedBox(height: WSize.gap2),
      ],
      ChunkyButton(
        key: const ValueKey('post-back-fair'),
        label: 'Back to the fair',
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ]);
  }
}
