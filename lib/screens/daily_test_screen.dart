import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_puzzle.dart';
import '../daily/daily_steps.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import '../util/format.dart';
import 'daily_challenge_screen.dart';

// For Ryan, to find the right letters and time for each step: play any mix as
// often as you like. Nothing here uses up the day, pays coins or counts as a
// win. Only in a build made with --dart-define=DAILY_TEST=true; never pass it
// for the friends' build.
const bool kDailyTest = bool.fromEnvironment('DAILY_TEST');

/// How a test round ended.
typedef DailyTryResult = ({bool won, int seconds});

/// One line of the list of tries.
String dailyTryLine(WordLevel level, DailyStep step, DailyRules rules, DailyTryResult result, String feel) =>
    '${level.info.name} ${step.label}: ${rules.line}'
    '${rules.finishOnSecretWord ? '' : ', ${rules.leftoverAllowed} left over'}. '
    '${result.won ? 'Won in ${formatSeconds(result.seconds)}' : 'Not finished'}. $feel';

class DailyTestScreen extends ConsumerStatefulWidget {
  const DailyTestScreen({super.key});

  @override
  ConsumerState<DailyTestScreen> createState() => _DailyTestScreenState();
}

class _DailyTestScreenState extends ConsumerState<DailyTestScreen> {
  static const _key = 'dailyTestTries';

  late WordLevel _level = ref.read(settingsProvider).wordLevel;
  DailyStep _step = DailyStep.medium;
  late int _letters, _seconds, _leftover;
  List<String> _tries = [];

  @override
  void initState() {
    super.initState();
    _reset();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _tries = prefs.getStringList(_key) ?? []);
    });
  }

  void _reset() {
    final rules = dailyRulesFor(_level, _step);
    _letters = rules.letters;
    _seconds = rules.seconds;
    _leftover = rules.leftoverAllowed;
  }

  DailyRules get _rules {
    final base = dailyRulesFor(_level, _step);
    return DailyRules(
      letters: _letters,
      boardSize: base.finishOnSecretWord ? base.boardSize : max(base.boardSize, _letters > 12 ? 10 : 8),
      clues: base.clues,
      leftoverAllowed: base.finishOnSecretWord ? _letters : _leftover,
      seconds: _seconds,
    );
  }

  Future<void> _play() async {
    final level = _level, step = _step, rules = _rules;
    // Any day's theme and hidden word, so every try is a new puzzle.
    final day = DateTime.utc(2027).add(Duration(days: Random().nextInt(20000)));
    final result = await Navigator.of(context).push<DailyTryResult>(MaterialPageRoute(
        builder: (_) => DailyChallengeScreen.practice(puzzle: dailyPuzzleFor(day, level, step, rules), day: day)));
    if (result == null || !mounted) return;
    var feel = 'No answer';
    await showWordlerDialog<void>(
      context,
      title: result.won ? 'Won in ${formatSeconds(result.seconds)}' : 'Not finished',
      bodyText: 'How was it for ${level.info.name} ${step.label}?',
      actions: [
        for (final f in ['Too easy', 'Just right', 'Too hard']) WordlerDialogAction(f, () => feel = f),
      ],
    );
    if (!mounted) return;
    setState(() => _tries = [dailyTryLine(level, step, rules, result, feel), ..._tries.take(99)]);
    await (await SharedPreferences.getInstance()).setStringList(_key, _tries);
  }

  Widget _row(String label, String value, VoidCallback? less, VoidCallback? more) => Row(
        children: [
          Expanded(child: Text(label, style: WText.bodyBold)),
          ChunkyIconButton(icon: Icons.remove, tooltip: 'Less $label', onPressed: less),
          SizedBox(width: 104, child: Text(value, style: WText.bodyBold, textAlign: TextAlign.center)),
          ChunkyIconButton(icon: Icons.add, tooltip: 'More $label', onPressed: more),
        ],
      );

  Widget _picks<T>(List<T> all, T now, String Function(T) label, void Function(T) onPick) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in all)
            ChunkyButton(
              label: label(v),
              size: ChunkySize.small,
              kind: v == now ? ChunkyKind.primary : ChunkyKind.secondary,
              onPressed: () => setState(() {
                onPick(v);
                _reset();
              }),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final hidden = dailyRulesFor(_level, _step).finishOnSecretWord;
    return WordlerScaffold(
      title: 'Daily test',
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          const Text("Play as often as you like. It doesn't use up today's puzzle or pay coins.", style: WText.body),
          const SizedBox(height: 12),
          _picks(WordLevel.values, _level, (l) => l.info.name, (l) => _level = l),
          const SizedBox(height: 8),
          _picks(DailyStep.values, _step, (s) => s.label, (s) => _step = s),
          const SizedBox(height: 12),
          ChunkyCard(
            child: Column(
              children: [
                _row('Letters', '$_letters', _letters > 6 ? () => setState(() => _letters--) : null,
                    _letters < 28 ? () => setState(() => _letters++) : null),
                const SizedBox(height: 8),
                _row('Clock', _seconds == 0 ? 'Off' : clockText(_seconds),
                    _seconds > 0 ? () => setState(() => _seconds = _seconds <= 60 ? 0 : _seconds - 30) : null,
                    _seconds < 900 ? () => setState(() => _seconds = _seconds == 0 ? 60 : _seconds + 30) : null),
                if (!hidden) ...[
                  const SizedBox(height: 8),
                  _row('Left over', '$_leftover', _leftover > 0 ? () => setState(() => _leftover--) : null,
                      _leftover < 4 ? () => setState(() => _leftover++) : null),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          ChunkyButton(label: 'Play this', size: ChunkySize.big, expand: true, onPressed: _play),
          if (_tries.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Your tries', style: WText.heading),
            for (final t in _tries)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, style: WText.body.copyWith(fontSize: 15))),
            const SizedBox(height: 12),
            ChunkyButton(
              label: 'Copy the list',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Clipboard.setData(ClipboardData(text: _tries.join('\n'))),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens the test page, in a test build only.
class DailyTestButton extends StatelessWidget {
  const DailyTestButton({super.key});

  @override
  Widget build(BuildContext context) => ChunkyButton(
        label: 'Test letters and time',
        kind: ChunkyKind.secondary,
        size: ChunkySize.small,
        expand: true,
        onPressed: () =>
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DailyTestScreen())),
      );
}
