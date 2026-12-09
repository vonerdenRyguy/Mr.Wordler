import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_seed.dart';
import '../dictionary/word_speaker.dart';
import '../learn/learn_controller.dart';
import '../learn/learn_word.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

// Word to Learn (spec-39): today's uncommon word in four quick cards:
// meet it, guess its meaning, read the full meaning, use it in a sentence.
// Nothing is graded; a wrong guess still shows the true meaning.

enum _Step { meet, guess, meaning, use, yourTurn }

class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key, this.now});

  /// Test hook: the moment to count from.
  final DateTime? now;

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  _Step _step = _Step.meet;
  int? _pickedMeaning;
  int? _pickedSentence;
  String? _ending;
  final _typed = TextEditingController();

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _go(_Step s) => setState(() => _step = s);

  Future<void> _finish(LearnWord w) async {
    final typed = _typed.text.trim();
    final own = typed.isNotEmpty
        ? typed
        : _ending == null
            ? null
            : '${w.starter} $_ending';
    final controller = ref.read(learnProvider.notifier);
    await controller.loaded;
    final first = controller.complete(w.word, _now, sentence: own);
    if (first) ref.read(portfolioProvider.notifier).addPlayReward(kLearnCoins);
    if (!mounted) return;
    await showRewardMoment(
      context,
      title: first ? 'New word learned!' : 'Word reviewed',
      word: w.title,
      message: first
          ? 'It is in your Word Book now. See you tomorrow for a new one.'
          : 'You already learned today\'s word.',
      coins: first ? kLearnCoins : 0,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(learnWordsProvider);
    final level = ref.watch(settingsProvider.select((s) => s.wordLevel));
    return WordlerScaffold(
      title: 'Word to learn',
      body: words.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('No word today.', style: WText.body)),
        data: (all) {
          if (all.isEmpty) return const Center(child: Text('No word today.', style: WText.body));
          final w = learnWordFor(_now, level, all);
          return _lesson(w, level);
        },
      ),
    );
  }

  Widget _lesson(LearnWord w, WordLevel level) {
    final seed = dailySeedForDate(_now);
    final steps = _Step.values.length;
    final index = _step.index;
    final older = level == WordLevel.builder || level == WordLevel.wordsmith;
    _pinned = null;
    final content = switch (_step) {
      _Step.meet => _meet(w),
      _Step.guess => _guess(w, seed),
      _Step.meaning => _meaning(w),
      _Step.use => _use(w, seed),
      _Step.yourTurn => _yourTurn(w, older),
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: WSize.gap2),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < steps; i++)
              Container(
                key: ValueKey('learn-dot-$i'),
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= index ? WColors.grass : WColors.boardCell,
                  border: Border.all(color: WColors.ink, width: 1.5),
                ),
              ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(WSize.screenPadding),
            children: content,
          ),
        ),
        if (_pinned != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, WSize.gap3),
              child: _pinned,
            ),
          ),
      ],
    );
  }

  // The step's one big button is pinned under the card (never scrolled away).
  Widget? _pinned;

  Widget _bottom(String label, VoidCallback? onTap, {String? key}) {
    _pinned = ChunkyButton(
      key: key == null ? null : ValueKey(key),
      label: label,
      size: ChunkySize.big,
      expand: true,
      onPressed: onTap,
    );
    return const SizedBox.shrink();
  }

  // 1. Meet it.
  List<Widget> _meet(LearnWord w) => [
        Text(w.theme.toUpperCase(), style: WText.label, textAlign: TextAlign.center),
        const SizedBox(height: WSize.gap3),
        ChunkyCard(
          child: Column(children: [
            Text(w.title, style: WText.title.copyWith(fontSize: 46), textAlign: TextAlign.center),
            Text(w.pos, style: WText.label),
            const SizedBox(height: WSize.gap3),
            ChunkyButton(
              key: const ValueKey('learn-hear'),
              label: 'Hear it',
              icon: Icons.volume_up,
              kind: ChunkyKind.secondary,
              onPressed: () => ref.read(wordSpeakerProvider).speak(w.word),
            ),
          ]),
        ),
        const SizedBox(height: WSize.gap3),
        const Text('Have you seen this word before? No wrong answer.',
            style: WText.bodyBold, textAlign: TextAlign.center),
        const SizedBox(height: WSize.gap2),
        Row(children: [
          Expanded(child: ChunkyButton(label: 'Yes', kind: ChunkyKind.secondary, onPressed: () => _go(_Step.guess))),
          const SizedBox(width: WSize.gap2),
          Expanded(
              child: ChunkyButton(
                  key: const ValueKey('learn-no'), label: 'Not yet', onPressed: () => _go(_Step.guess))),
        ]),
      ];

  // 2. Guess what it means.
  List<Widget> _guess(LearnWord w, int seed) {
    final choices = meaningChoices(w, seed);
    final picked = _pickedMeaning;
    return [
      Text(w.title, style: WText.title.copyWith(fontSize: 38), textAlign: TextAlign.center),
      const SizedBox(height: WSize.gap2),
      const Text('What do you think it means?', style: WText.bodyBold, textAlign: TextAlign.center),
      const SizedBox(height: WSize.gap3),
      for (var i = 0; i < choices.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: WSize.gap2),
          child: _OptionCard(
            key: ValueKey('learn-meaning-$i'),
            text: choices[i].text,
            state: picked == null
                ? _OptionState.open
                : choices[i].right
                    ? _OptionState.right
                    : picked == i
                        ? _OptionState.wrong
                        : _OptionState.faded,
            onTap: picked == null ? () => setState(() => _pickedMeaning = i) : null,
          ),
        ),
      if (picked != null) ...[
        const SizedBox(height: WSize.gap2),
        Text(
          choices[picked].right ? 'Yes! You knew it.' : 'Good try. Here is what it really means.',
          style: WText.bodyBold,
          textAlign: TextAlign.center,
        ),
        _bottom('See the full meaning', () => _go(_Step.meaning), key: 'learn-next'),
      ],
    ];
  }

  // 3. The full meaning.
  List<Widget> _meaning(LearnWord w) => [
        ChunkyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.title, style: WText.heading.copyWith(fontSize: 32)),
            Text(w.pos, style: WText.label),
            const SizedBox(height: WSize.gap2),
            Text('${w.meaning[0].toUpperCase()}${w.meaning.substring(1)}.', style: WText.bodyBold),
            const SizedBox(height: WSize.gap3),
            _Fact(icon: Icons.format_quote, title: 'In a sentence', text: w.example),
            _Fact(icon: Icons.lightbulb_outline, title: 'Remember it', text: w.hook),
            _Fact(icon: Icons.history_edu, title: 'Where it comes from', text: w.origin),
            _Fact(icon: Icons.link, title: 'A cousin of', text: w.cousin),
          ]),
        ),
        _bottom('Use it!', () => _go(_Step.use), key: 'learn-next'),
      ];

  // 4. Use it: which sentence fits?
  List<Widget> _use(LearnWord w, int seed) {
    final choices = sentenceChoices(w, seed);
    final picked = _pickedSentence;
    return [
      Text('Which sentence fits "${w.word}"?', style: WText.heading.copyWith(fontSize: 24), textAlign: TextAlign.center),
      const SizedBox(height: WSize.gap3),
      for (var i = 0; i < choices.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: WSize.gap2),
          child: _OptionCard(
            key: ValueKey('learn-sentence-$i'),
            text: picked != null && choices[i].right ? choices[i].text.replaceAll('____', w.word.toUpperCase()) : choices[i].text,
            state: picked == null
                ? _OptionState.open
                : choices[i].right
                    ? _OptionState.right
                    : picked == i
                        ? _OptionState.wrong
                        : _OptionState.faded,
            onTap: picked == null ? () => setState(() => _pickedSentence = i) : null,
          ),
        ),
      if (picked != null) ...[
        const SizedBox(height: WSize.gap2),
        Text(choices[picked].right ? 'That one fits!' : 'Close! This is the one that fits.',
            style: WText.bodyBold, textAlign: TextAlign.center),
        _bottom('Your turn', () => _go(_Step.yourTurn), key: 'learn-next'),
      ],
    ];
  }

  // Your turn: finish a sentence, optional.
  List<Widget> _yourTurn(LearnWord w, bool older) => [
        Text('Your turn! Use "${w.word}" yourself.', style: WText.heading.copyWith(fontSize: 24), textAlign: TextAlign.center),
        const SizedBox(height: WSize.gap2),
        const Text('This is just for you. Nobody grades it.', style: WText.label, textAlign: TextAlign.center),
        const SizedBox(height: WSize.gap3),
        ChunkyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${w.starter} ...', style: WText.bodyBold),
            const SizedBox(height: WSize.gap2),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < w.endings.length; i++)
                ChoiceChip(
                  key: ValueKey('learn-ending-$i'),
                  label: Text(w.endings[i], style: WText.body),
                  selected: _ending == w.endings[i],
                  onSelected: (_) => setState(() {
                    _ending = w.endings[i];
                    _typed.clear();
                  }),
                ),
            ]),
            if (older) ...[
              const SizedBox(height: WSize.gap3),
              TextField(
                key: const ValueKey('learn-typed'),
                controller: _typed,
                maxLength: 120,
                style: WText.body,
                decoration: InputDecoration(
                  hintText: 'Or write your own sentence with ${w.word}',
                  helperText: 'Stays on this phone.',
                ),
                onChanged: (_) => setState(() => _ending = null),
              ),
            ],
          ]),
        ),
        _bottom('Finish', () => _finish(w), key: 'learn-finish'),
      ];
}

enum _OptionState { open, right, wrong, faded }

class _OptionCard extends StatelessWidget {
  const _OptionCard({super.key, required this.text, required this.state, required this.onTap});

  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _OptionState.right => WColors.leaf,
      _OptionState.wrong => WColors.coral.withOpacity(0.35),
      _ => WColors.card,
    };
    return Opacity(
      opacity: state == _OptionState.faded ? 0.55 : 1,
      child: Semantics(
        button: onTap != null,
        label: switch (state) {
          _OptionState.right => 'Right answer: $text',
          _OptionState.wrong => 'Not this one: $text',
          _ => text,
        },
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color,
              border: Border.all(color: WColors.ink, width: 2.5),
              borderRadius: BorderRadius.circular(WSize.radiusChip),
              boxShadow: onTap == null ? null : wLip(WSize.lipSmall),
            ),
            child: Row(children: [
              Expanded(child: Text(text, style: WText.body)),
              if (state == _OptionState.right) const Icon(Icons.check_circle, color: WColors.ink),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: WSize.gap3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: WColors.ink, size: 24),
          const SizedBox(width: WSize.gap2),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: WText.label),
              Text(text, style: WText.body),
            ]),
          ),
        ]),
      );
}
