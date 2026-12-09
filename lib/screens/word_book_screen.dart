import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../learn/learn_controller.dart';
import '../learn/learn_word.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

// The Word Book (spec-39): every word learned, with a stamp that grows when
// you still remember it after 3 days (silver) and 10 days (gold). Words that
// are due get a one-tap "Do you still remember?" quiz.

String stampName(int stage) => const ['Bronze', 'Silver', 'Gold'][stage.clamp(0, 2)];

Color stampColor(int stage) => const [Color(0xFFC98B4E), Color(0xFFB8C2CC), Color(0xFFF2C233)][stage.clamp(0, 2)];

class WordBookScreen extends ConsumerWidget {
  const WordBookScreen({super.key, this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final save = ref.watch(learnProvider);
    final words = ref.watch(learnWordsProvider).valueOrNull ?? const <LearnWord>[];
    final today = now ?? DateTime.now();
    final due = save.due(today);
    return WordlerScaffold(
      title: 'Word Book',
      body: save.book.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(WSize.screenPadding),
                child: Text('Learn today\'s word and it will be stamped in here.',
                    style: WText.body, textAlign: TextAlign.center),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(WSize.screenPadding),
              children: [
                Text('${save.book.length} ${save.book.length == 1 ? 'word' : 'words'} learned',
                    style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
                const SizedBox(height: WSize.gap3),
                if (due.isNotEmpty) ...[
                  ChunkyCard(
                    key: const ValueKey('book-review'),
                    onTap: () => _review(context, ref, due.first, words),
                    child: Row(children: [
                      const Icon(Icons.refresh, color: WColors.ink, size: 28),
                      const SizedBox(width: WSize.gap3),
                      Expanded(
                        child: Text('Do you still remember? ${due.length} to try',
                            style: WText.heading.copyWith(fontSize: 20)),
                      ),
                      const Icon(Icons.chevron_right, color: WColors.ink),
                    ]),
                  ),
                  const SizedBox(height: WSize.gap3),
                ],
                for (final e in save.book.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: WSize.gap2),
                    child: _BookRow(entry: e, word: learnWordNamed(e.word, words)),
                  ),
              ],
            ),
    );
  }

  Future<void> _review(BuildContext context, WidgetRef ref, BookEntry e, List<LearnWord> words) async {
    final w = learnWordNamed(e.word, words);
    if (w == null) return;
    final choices = reviewChoices(w, words, e.word.hashCode & 0xffff);
    final right = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ReviewDialog(word: w, choices: choices),
    );
    if (right == true) ref.read(learnProvider.notifier).remembered(e.word);
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.word, required this.choices});

  final LearnWord word;
  final List<LearnChoice> choices;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final right = picked != null && widget.choices[picked].right;
    return Dialog(
      backgroundColor: WColors.paper,
      child: Padding(
        padding: const EdgeInsets.all(WSize.screenPadding),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('What does "${widget.word.word}" mean?', style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
          const SizedBox(height: WSize.gap3),
          for (var i = 0; i < widget.choices.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap2),
              child: GestureDetector(
                key: ValueKey('review-choice-$i'),
                onTap: picked == null ? () => setState(() => _picked = i) : null,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: picked == null
                        ? WColors.card
                        : widget.choices[i].right
                            ? WColors.leaf
                            : picked == i
                                ? WColors.coral.withOpacity(0.35)
                                : WColors.card,
                    border: Border.all(color: WColors.ink, width: 2),
                    borderRadius: BorderRadius.circular(WSize.radiusChip),
                  ),
                  child: Text(widget.choices[i].text, style: WText.body),
                ),
              ),
            ),
          if (picked != null) ...[
            Text(right ? 'You remembered! The stamp grows.' : 'Not quite. You will try again soon.',
                style: WText.bodyBold, textAlign: TextAlign.center),
            const SizedBox(height: WSize.gap2),
            ChunkyButton(label: 'OK', onPressed: () => Navigator.of(context).pop(right)),
          ],
        ]),
      ),
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({required this.entry, required this.word});

  final BookEntry entry;
  final LearnWord? word;

  @override
  Widget build(BuildContext context) {
    final title = word?.title ?? '${entry.word[0].toUpperCase()}${entry.word.substring(1)}';
    return ChunkyCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          label: '${stampName(entry.stage)} stamp',
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(right: WSize.gap3, top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: stampColor(entry.stage),
              border: Border.all(color: WColors.ink, width: 2),
            ),
            child: const Icon(Icons.star, size: 18, color: WColors.ink),
          ),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: WText.heading.copyWith(fontSize: 22)),
            if (word != null) Text(word!.meaning, style: WText.body),
            if (entry.sentence != null) ...[
              const SizedBox(height: 4),
              Text('You wrote: ${entry.sentence}', style: WText.label),
            ],
          ]),
        ),
      ]),
    );
  }
}
