import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../villagers/garden_job.dart';
import '../villagers/garden_words.dart';

// Helping in the Garden (spec-42, boards GT1-GT7): a villager has planted a
// word, and adding the right pieces grows three more. It lies over the planet,
// which shows the garden and the villager above it.

/// What the garden behind should show: the villager asking, working, or happy.
enum GardenStage { ask, grow, bloom }

/// What a finished job gave.
typedef GardenReward = ({int coins, bool heart});

/// The card before flying there. True to go.
class GardenNeedCard extends StatelessWidget {
  const GardenNeedCard({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('$name needs a hand', style: WText.heading)),
          const SizedBox(height: WSize.gap1),
          const Text('Something in the garden won\'t grow.', style: WText.body),
          const SizedBox(height: WSize.gap4),
          _Pair(
            ChunkyButton(
                label: 'Later', kind: ChunkyKind.secondary, expand: true, onPressed: () => Navigator.of(context).pop(false)),
            ChunkyButton(label: 'Help', expand: true, onPressed: () => Navigator.of(context).pop(true)),
          ),
        ],
      );
}

class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right);
  final Widget left, right;

  @override
  Widget build(BuildContext context) =>
      Row(children: [Expanded(child: left), const SizedBox(width: WSize.gap3), Expanded(child: right)]);
}

const _petals = [WColors.coral, WColors.lilac, WColors.sky];

/// A flower in bloom, or the sprout it was.
class GardenFlower extends StatelessWidget {
  const GardenFlower({super.key, required this.color, this.open = true, this.size = 58});
  final Color color;
  final bool open;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _FlowerPainter(color, open));
}

class _FlowerPainter extends CustomPainter {
  const _FlowerPainter(this.color, this.open);
  final Color color;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = WColors.ink;
    canvas.drawLine(
        Offset(30, open ? 30 : 35),
        const Offset(30, 57),
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = WColors.grass);
    if (!open) {
      for (final s in const [-1.0, 1.0]) {
        final leaf = Path()
          ..moveTo(30, 44)
          ..quadraticBezierTo(30 + 13 * s, 43, 30 + 15 * s, 31)
          ..quadraticBezierTo(30 + 2 * s, 32, 30, 44);
        canvas
          ..drawPath(leaf, Paint()..color = WColors.leaf)
          ..drawPath(leaf, line);
      }
      return;
    }
    for (var i = 0; i < 6; i++) {
      canvas
        ..save()
        ..translate(30, 24)
        ..rotate(i * math.pi / 3);
      final petal = Rect.fromCenter(center: const Offset(0, -13), width: 16, height: 20);
      canvas
        ..drawOval(petal, Paint()..color = color)
        ..drawOval(petal, line)
        ..restore();
    }
    canvas
      ..drawCircle(const Offset(30, 24), 7, Paint()..color = WColors.sun)
      ..drawCircle(const Offset(30, 24), 7, line);
  }

  @override
  bool shouldRepaint(_FlowerPainter old) => old.color != color || old.open != open;
}

enum _Step { review, ask, grow, bloom }

class GardenJobScreen extends ConsumerStatefulWidget {
  const GardenJobScreen({super.key, required this.name, required this.onStage, required this.onDone, this.now = DateTime.now});

  /// The villager who asked.
  final String name;
  final void Function(GardenStage stage) onStage;

  /// Everything is in bloom for the first time today: pays, and says what.
  final GardenReward Function() onDone;
  final DateTime Function() now;

  @override
  ConsumerState<GardenJobScreen> createState() => _GardenJobScreenState();
}

class _GardenJobScreenState extends ConsumerState<GardenJobScreen> {
  GardenReview? _review;
  late _Step _step;
  String? _answer;
  GardenPiece? _picked;
  // Under the word: what just happened.
  ({String word, String text, Color color})? _note;
  int _hints = 0;
  GardenReward? _reward;
  final _meanings = <String, String>{};

  GardenJob get _job => ref.read(gardenProvider)!.job!;
  _Step get _begin => _job.inBloom ? _Step.bloom : (_job.grown.isEmpty ? _Step.ask : _Step.grow);
  WordLevel get _level => kGardenPlants.entries.firstWhere((e) => e.value.contains(_job.words)).key;
  bool get _sprout => _level == WordLevel.sprout;

  @override
  void initState() {
    super.initState();
    final review = _review = ref.read(gardenProvider)?.dueReview(widget.now());
    _step = review != null ? _Step.review : _begin;
    final words = {
      ..._job.words.grows.values,
      if (review != null) ...gardenPlantOf(review.plant)!.grows.values,
    };
    for (final w in words) {
      ref.read(definitionServiceProvider).getDefinition(w).then((m) {
        if (mounted && m != null) setState(() => _meanings[w] = m);
      });
    }
    if (_step == _Step.grow || _step == _Step.bloom) WidgetsBinding.instance.addPostFrameCallback((_) => _go(_step));
  }

  void _go(_Step step) {
    if (!mounted) return;
    setState(() {
      _step = step;
      _note = null;
      _picked = null;
    });
    if (step == _Step.bloom && _reward == null) {
      final reward = widget.onDone();
      setState(() => _reward = reward);
    }
    widget.onStage(switch (step) {
      _Step.review || _Step.ask => GardenStage.ask,
      _Step.grow => GardenStage.grow,
      _Step.bloom => GardenStage.bloom,
    });
    if (step == _Step.bloom) playSfx(context, Sfx.reward);
  }

  void _say(String text) => ref.read(wordSpeakerProvider).speak(text);

  String get _askLine {
    final plant = _job.words, w = plant.word;
    return switch (_level) {
      WordLevel.sprout => 'I planted $w. Change its first letter and a new word grows. Can you help me grow three?',
      WordLevel.explorer => 'I planted $w. Words grow when you add a piece to them. Can you help me grow three?',
      WordLevel.wordsmith when plant.root == null =>
        'I planted $w. Add a piece and it grows, and sometimes its spelling changes a little. Can you help me grow three?',
      WordLevel.wordsmith =>
        'I planted $w. It\'s an old root that means "${plant.root}", and words grow from it. Can you help me grow three?',
    };
  }

  // ── Growing ───────────────────────────────────────────────────────────────

  void _pick(GardenPiece p) {
    playSfx(context, Sfx.clack);
    setState(() {
      _picked = _picked == p ? null : p;
      _note = null;
    });
  }

  void _plant() {
    final p = _picked;
    if (p == null) return;
    final plant = _job.words, word = plant.grows[p];
    if (word == null) {
      playSfx(context, Sfx.tap);
      final wrong = plant.joined(p), means = kPieceMeans[p.before ? '${p.text}-' : '-${p.text}'];
      setState(() {
        _picked = null;
        _note = (
          word: '$wrong isn\'t a word.',
          text: _sprout || means == null
              ? 'Try another letter.'
              : '${p.text} means "${means.$1}", as in ${means.$2}. Try another piece.',
          color: WColors.coralTint,
        );
      });
      return;
    }
    playSfx(context, Sfx.word);
    ref.read(gardenProvider.notifier).grow(word);
    if (_sprout) _say(word);
    if (_job.inBloom) return _go(_Step.bloom);
    setState(() {
      _picked = null;
      _hints = 0;
      _note = (word: word, text: _meanings[word] ?? 'A new word!', color: WColors.leafTint);
    });
  }

  String get _next => _job.words.grows.values.firstWhere((w) => !_job.grown.contains(w));

  void _hint() {
    final word = _next;
    ref.read(gardenProvider.notifier).needHelp(word);
    playSfx(context, Sfx.tap);
    if (_sprout) _say(word);
    setState(() {
      _hints = math.min(_hints + 1, 2);
      _picked = null;
      _note = (
        word: 'Find the word that means:',
        text: _meanings[word] ?? 'It starts with ${word[0]} and has ${word.length} letters.',
        color: WColors.sunTint,
      );
    });
  }

  // ── The look ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.watch(gardenProvider);
    final reduce = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final growing = _step == _Step.grow;
    final panel = switch (_step) {
      _Step.review => _reviewPanel(),
      _Step.ask => _askPanel(),
      _Step.grow => _growPanel(),
      _Step.bloom => _bloomPanel(),
    };
    return Material(
      type: MaterialType.transparency,
      child: Stack(children: [
        if (_step != _Step.bloom)
          Positioned(
            left: WSize.screenPadding,
            top: pad.top + WSize.gap3,
            child: ChunkyIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
          ),
        Positioned(
          left: growing ? 0 : WSize.screenPadding,
          right: growing ? 0 : WSize.screenPadding,
          bottom: growing ? 0 : pad.bottom + WSize.gap4,
          child: AnimatedSwitcher(
            duration: Duration(milliseconds: reduce ? 0 : 220),
            child: Container(
              key: ValueKey(_step),
              constraints: BoxConstraints(
                minHeight: growing ? size.height * 0.55 : 0,
                maxHeight: growing ? size.height * 0.68 : size.height - pad.vertical - 90,
              ),
              decoration: BoxDecoration(
                color: growing ? WColors.paper : WColors.card,
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: growing
                    ? const BorderRadius.vertical(top: Radius.circular(WSize.radiusHero))
                    : BorderRadius.circular(WSize.radiusCard),
                boxShadow: growing ? null : wLip(WSize.lip),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(WSize.gap4), child: panel)),
                  // Always in reach, however large the text.
                  if (growing)
                    Padding(
                      padding: EdgeInsets.fromLTRB(WSize.gap4, 0, WSize.gap4, WSize.gap4 + pad.bottom),
                      child: _Pair(
                        ChunkyButton(label: 'Hint', kind: ChunkyKind.secondary, expand: true, onPressed: _hint),
                        ChunkyButton(label: 'Plant it', expand: true, onPressed: _picked == null ? null : _plant),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _heading(String text, {Widget? right}) => Row(children: [
        Expanded(child: Semantics(header: true, child: Text(text, style: WText.heading))),
        if (right != null) right,
      ]);

  Widget _hear(String text) =>
      ChunkyIconButton(icon: Icons.volume_up_rounded, tooltip: 'Hear it', onPressed: () => _say(text));

  Widget _tiles(String word, double side) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final l in word.split(''))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: SizedBox(width: side, height: side, child: LetterTile(letter: l)),
          ),
      ]);

  Widget _askPanel() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(widget.name, right: _hear(_askLine)),
          const SizedBox(height: WSize.gap2),
          Text('"$_askLine"', style: WText.body),
          const SizedBox(height: WSize.gap4),
          Center(child: FittedBox(child: _tiles(_job.words.word, 46))),
          const SizedBox(height: WSize.gap4),
          ChunkyButton(label: 'Let\'s grow it', expand: true, onPressed: () => _go(_Step.grow)),
        ],
      );

  Widget _slot(bool before) {
    final p = _picked?.before == before ? _picked : null;
    return Container(
      key: ValueKey(before ? 'garden-slot-before' : 'garden-slot-after'),
      width: _sprout ? 48 : 78,
      height: 52,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: p == null ? WColors.boardCell : WColors.tileGlow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p == null ? WColors.muted : WColors.ink, width: p == null ? 2 : WSize.outline),
      ),
      child: p == null
          ? null
          : FittedBox(child: Text(p.text, textScaler: TextScaler.noScaling, style: WText.buttonBig.copyWith(color: WColors.ink))),
    );
  }

  Widget _growPanel() {
    final job = _job, plant = job.words, note = _note;
    final hinted = _hints >= 2 ? plant.pieceFor(_next) : null;
    final before = plant.pieces.any((p) => p.before), after = plant.pieces.any((p) => !p.before);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Grow the word', right: Text('${job.grown.length} of ${plant.grows.length}', style: WText.bodyBold)),
        const SizedBox(height: WSize.gap1),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < plant.grows.length; i++)
            Expanded(
              child: Column(children: [
                GardenFlower(color: _petals[i % 3], open: i < job.grown.length, size: 54),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(i < job.grown.length ? job.grown[i] : '?',
                      style: WText.buttonSmall.copyWith(color: i < job.grown.length ? WColors.ink : WColors.muted)),
                ),
              ]),
            ),
        ]),
        const SizedBox(height: WSize.gap3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (before) _slot(true),
            const SizedBox(width: 5),
            _tiles(plant.base, 42),
            const SizedBox(width: 5),
            if (after) _slot(false),
          ]),
        ),
        const SizedBox(height: WSize.gap3),
        if (note == null)
          Text(
            plant.root == null
                ? (_sprout ? 'Pick a letter for the front.' : 'Pick a piece to add to ${plant.word}.')
                : '${plant.word} means "${plant.root}". Pick a piece to add.',
            textAlign: TextAlign.center,
            style: WText.body,
          )
        else
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: note.color, borderRadius: BorderRadius.circular(16)),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${note.word} ', style: WText.bodyBold),
                TextSpan(text: note.text),
              ], style: WText.body)),
            ),
          ),
        const SizedBox(height: WSize.gap4),
        Wrap(alignment: WrapAlignment.center, spacing: WSize.gap2, runSpacing: WSize.gap3, children: [
          for (final p in plant.pieces)
            _PieceButton(
              piece: p,
              used: job.grown.contains(plant.grows[p]),
              picked: _picked == p,
              glow: hinted == p,
              onTap: () => _pick(p),
            ),
        ]),
      ],
    );
  }

  Widget _meaningRow(int i, String word) => Padding(
        padding: const EdgeInsets.only(bottom: WSize.gap2),
        child: Row(children: [
          GardenFlower(color: _petals[i % 3], size: 44),
          const SizedBox(width: WSize.gap3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(word, style: WText.button.copyWith(color: WColors.ink)),
              if (_meanings[word] case final m?) Text(m, style: WText.body.copyWith(fontSize: 16)),
            ]),
          ),
        ]),
      );

  Widget _bloomPanel() {
    final reward = _reward;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
            header: true,
            liveRegion: true,
            child: Text('In bloom!', textAlign: TextAlign.center, style: WText.title.copyWith(fontSize: 30))),
        const SizedBox(height: WSize.gap2),
        for (final (i, w) in _job.grown.indexed) _meaningRow(i, w),
        if (reward != null && reward.coins > 0)
          Padding(
            padding: const EdgeInsets.only(top: WSize.gap1, bottom: WSize.gap3),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.monetization_on, color: WColors.sun, size: 28),
              Text(' +${reward.coins}', style: WText.buttonBig.copyWith(color: WColors.ink)),
              if (reward.heart) ...[
                const SizedBox(width: WSize.gap4),
                const Icon(Icons.favorite, color: WColors.brick, size: 28),
                Text(' Fuller!', style: WText.buttonBig.copyWith(color: WColors.ink)),
              ],
            ]),
          ),
        ChunkyButton(label: 'Collect', expand: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  // ── A few days later ──────────────────────────────────────────────────────

  void _choose(String word) {
    final r = _review!;
    final right = word == r.word;
    playSfx(context, right ? Sfx.word : Sfx.tap);
    ref.read(gardenProvider.notifier).answered(r, widget.now(), right: right);
    setState(() => _answer = word);
  }

  Widget _reviewPanel() {
    final r = _review!, plant = gardenPlantOf(r.plant)!, answer = _answer, meaning = _meanings[r.word];
    final words = [
      for (final p in plant.pieces)
        if (plant.grows[p] case final w?) w,
    ];
    final ask = 'Which flower means: ${meaning ?? 'the one that starts with ${r.word[0]}'}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
            answer == null
                ? 'Remember this one?'
                : answer == r.word
                    ? 'You remembered!'
                    : 'It was ${r.word}',
            right: _hear(answer == null ? ask : r.word)),
        const SizedBox(height: WSize.gap2),
        if (answer == null) ...[
          Text(ask, style: WText.body),
          const SizedBox(height: WSize.gap3),
          for (final (i, w) in words.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap3),
              child: Semantics(
                button: true,
                label: w,
                child: GestureDetector(
                  key: ValueKey('garden-choice-$w'),
                  onTap: () => _choose(w),
                  child: ExcludeSemantics(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: WColors.white,
                        borderRadius: BorderRadius.circular(WSize.radiusButton),
                        border: Border.all(color: WColors.ink, width: WSize.outline),
                        boxShadow: wLip(WSize.lip),
                      ),
                      child: Row(children: [
                        GardenFlower(color: _petals[i % 3], size: 38),
                        const SizedBox(width: WSize.gap3),
                        Text(w, style: WText.button.copyWith(color: WColors.ink)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ] else ...[
          _meaningRow(math.max(0, words.indexOf(r.word)), r.word),
          if (answer != r.word) _meaningRow(math.max(0, words.indexOf(answer)), answer),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(label: 'Next', expand: true, onPressed: () => _go(_begin)),
        ],
      ],
    );
  }
}

class _PieceButton extends StatelessWidget {
  const _PieceButton({required this.piece, required this.used, required this.picked, required this.glow, required this.onTap});
  final GardenPiece piece;
  final bool used, picked, glow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: !used,
        selected: picked,
        label: piece.before ? '${piece.text}, goes before' : '${piece.text}, goes after',
        child: GestureDetector(
          key: ValueKey('garden-piece-${piece.text}'),
          onTap: used ? null : onTap,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: 58, minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: used
                    ? WColors.boardCell
                    : picked || glow
                        ? WColors.sun
                        : WColors.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: used ? WColors.muted : WColors.ink, width: used ? 2 : WSize.outline),
                boxShadow: used ? null : wLip(WSize.lipSmall),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(piece.text, style: WText.buttonBig.copyWith(color: used ? WColors.muted : WColors.ink)),
              ),
            ),
          ),
        ),
      );
}
