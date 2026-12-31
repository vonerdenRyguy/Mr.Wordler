import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

// A plain-words summary of what Mr. Wordler keeps. The same text (longer) is
// in firebase/hosting/privacy/index.html. DRAFT: not yet reviewed by a lawyer.

const List<(String, String)> kPrivacyLines = [
  (
    'On your phone',
    'Your village, coins, streaks and settings are saved on your phone. '
        'Playing alone needs no account and sends nothing anywhere.',
  ),
  (
    'If you join a family online',
    'We keep a first name or nickname, your birth year (never the day or '
        'month), the words and buildings you add to the shared planet, and '
        'the gifts, cheers, drawings, messages and game moves you send. Only '
        'the last 10 messages are kept. Grown-ups sign in with '
        'Google, Apple or an emailed link. Children under 13 sign in without an '
        'email, and a grown-up in the family must say yes before they join.',
  ),
  (
    'Who can see it',
    'Only people in your family. Nobody else can write to you. Under 18, '
        'messages are ready-made words, until a grown-up in the family turns '
        'typing on. Anyone can ask a grown-up to look at a message.',
  ),
  (
    'Looking up words',
    'When a word has no meaning built in, the app may ask a public '
        'dictionary website for it. Only the word is sent.',
  ),
  (
    'No ads, no selling',
    'The app has no ads and no trackers, and we never sell or share your '
        'information.',
  ),
  (
    'Deleting',
    'To remove a family account and its data, send feedback from Settings '
        'or write to the address on the privacy page and we will delete it.',
  ),
];

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return WordlerScaffold(
      title: 'Privacy',
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          for (final (head, body) in kPrivacyLines) ...[
            Text(head, style: WText.heading.copyWith(fontSize: 22)),
            const SizedBox(height: WSize.gap2),
            Text(body, style: WText.body),
            const SizedBox(height: WSize.gap4),
          ],
        ],
      ),
    );
  }
}
