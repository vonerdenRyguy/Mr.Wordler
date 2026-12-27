import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sound/sound_service.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import 'word_landing.dart';

/// An extra note the banner adds after a word, e.g. "HORSE · Secret word!".
/// Returns null for an ordinary word (the default for every word). A mode
/// overrides this in its own ProviderScope.
final landingNoteProvider = Provider<String? Function(String word)>((ref) => (_) => null);

/// XP a word just earned, shown as a small gold sticker under the word
/// banner (the village sets it after working out the reward). [seq] goes up
/// with every gain so two equal gains in a row both show.
typedef LandingXp = ({int xp, int seq});
final landingXpProvider = StateProvider<LandingXp?>((ref) => null);

/// Sets [landingXpProvider] to a new gain of [xp].
void showLandingXp(WidgetRef ref, int xp) {
  if (xp <= 0) return;
  final last = ref.read(landingXpProvider);
  ref.read(landingXpProvider.notifier).state = (xp: xp, seq: (last?.seq ?? 0) + 1);
}

/// A short sentence under the word: why it cleared no fog. [seq] goes up each
/// time so the same note shows again.
typedef LandingHint = ({String text, int seq});
final landingHintProvider = StateProvider<LandingHint?>((ref) => null);

/// Sets [landingHintProvider] to [text].
void showLandingHint(WidgetRef ref, String text) {
  final last = ref.read(landingHintProvider);
  ref.read(landingHintProvider.notifier).state = (text: text, seq: (last?.seq ?? 0) + 1);
}

const _bannerMs = 1400;
const _hintMs = 4000; // long enough to read a sentence
const _inMs = 200;
const _outMs = 300;

/// The word(s) a landed tile just made, shown big over the top of the
/// board for a moment. Sits outside the board's zoom so it's always full
/// size, and never blocks a drag.
class WordLandingBanner extends ConsumerStatefulWidget {
  const WordLandingBanner({super.key});

  @override
  ConsumerState<WordLandingBanner> createState() => _WordLandingBannerState();
}

class _WordLandingBannerState extends ConsumerState<WordLandingBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  String? _text;
  int? _xp;
  String? _hint;
  int _ms = _bannerMs;
  int _lastXpSeq = 0;
  int _lastSeq = -1;
  int _lastClackSeq = -1;

  // The letter the hint and the XP on show belong to. They can arrive before
  // or after that letter's word: the village and the banner each check the
  // board on their own.
  int _extrasSeq = -1;

  void _startExtras() {
    if (_extrasSeq == _lastClackSeq) return;
    _extrasSeq = _lastClackSeq;
    _xp = null;
    _hint = null;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: _bannerMs))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _text = null;
            _xp = null;
            _hint = null;
          });
        }
      });
  }

  void _setMs(int ms) {
    _ms = ms;
    _controller.duration = Duration(milliseconds: ms);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TileLanding?>(tileLandingProvider, (prev, next) {
      if (next == null) return;
      final sound = ref.read(soundProvider);
      // Every tile that lands clacks (spec-12); a word chimes, a magic
      // word chimes brighter.
      if (next.words.isEmpty) {
        if (next.seq != _lastClackSeq) {
          _lastClackSeq = next.seq;
          sound.play(Sfx.clack);
        }
        return;
      }
      if (next.seq == _lastSeq) return;
      _lastSeq = next.seq;
      sound.play(next.words.any((w) => magicWordFor(w.word) != null) ? Sfx.magic : Sfx.word);
      final noteFor = ref.read(landingNoteProvider);
      _lastClackSeq = next.seq;
      setState(() {
        _startExtras();
        _text = next.words.map((w) {
          final note = noteFor(w.word);
          return note == null ? w.word : '${w.word} · $note';
        }).join(' · ');
      });
      _setMs(_hint == null ? _bannerMs : _hintMs);
      HapticFeedback.lightImpact();
      _controller.forward(from: 0);
    });

    ref.listen<LandingXp?>(landingXpProvider, (prev, next) {
      if (next == null || next.seq == _lastXpSeq) return;
      _lastXpSeq = next.seq;
      final showing = _text != null && _controller.isAnimating;
      setState(() {
        _startExtras();
        // Gains while the word is still up add to its sticker; a gain after
        // it has gone shows the sticker on its own.
        _xp = (showing ? (_xp ?? 0) : 0) + next.xp;
        _text ??= '';
      });
      if (!showing || _controller.value > 0.5) _controller.forward(from: showing ? 0.3 : 0);
    });

    ref.listen<LandingHint?>(landingHintProvider, (prev, next) {
      if (next == null) return;
      // The word stays up, and longer, so there is time to read.
      final at = _text != null && _controller.isAnimating ? _controller.value * _ms : 0.0;
      _setMs(_hintMs);
      setState(() {
        _startExtras();
        _hint = next.text;
        _text ??= '';
      });
      _controller.forward(from: at / _hintMs);
    });

    final text = _text;
    if (text == null) return const SizedBox.shrink();
    final xp = _xp;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final ms = _controller.value * _ms;
            final fadeIn = (ms / _inMs).clamp(0.0, 1.0);
            final fadeOut = ((_ms - ms) / _outMs).clamp(0.0, 1.0);
            final opacity = reduceMotion ? 1.0 : (fadeIn < 1 ? fadeIn : fadeOut);
            final slide = reduceMotion ? 0.0 : -12 * (1 - Curves.easeOut.transform(fadeIn));
            return Opacity(
              opacity: opacity,
              child: Transform.translate(offset: Offset(0, slide), child: child),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (text.isNotEmpty) _wordBox(text),
              if (xp != null) _XpSticker(key: ValueKey('xp-sticker-$_lastXpSeq'), xp: xp, reduceMotion: reduceMotion),
              if (_hint case final hint?) _hintBox(hint),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hintBox(String hint) => Container(
        key: const ValueKey('landing-hint'),
        margin: const EdgeInsets.only(top: 6, left: 16, right: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: WColors.card,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x553B2A1E), offset: Offset(0, 2), blurRadius: 4)],
        ),
        child: Text(hint, textAlign: TextAlign.center, style: WText.bodyBold),
      );

  Widget _wordBox(String text) => Container(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6E0),
              border: Border.all(color: const Color(0xFF3B2A1E), width: 3),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0xFF3B2A1E), offset: Offset(0, 4), blurRadius: 0)],
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'LilitaOne',
                fontSize: 26,
                letterSpacing: 1.5,
                color: Color(0xFF3B2A1E),
                height: 1.1,
              ),
            ),
          );
}

/// "★ +12 XP": a small gold sticker that pops in under the word.
class _XpSticker extends StatefulWidget {
  const _XpSticker({super.key, required this.xp, required this.reduceMotion});

  final int xp;
  final bool reduceMotion;

  @override
  State<_XpSticker> createState() => _XpStickerState();
}

class _XpStickerState extends State<_XpSticker> with SingleTickerProviderStateMixin {
  late final AnimationController _pop;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))..forward();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF3B2A1E);
    final sticker = Semantics(
      label: 'Plus ${widget.xp} XP',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('xp-pop'),
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.fromLTRB(8, 2, 12, 3),
        decoration: BoxDecoration(
          color: const Color(0xFFF6C443),
          border: Border.all(color: ink, width: 2.5),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [BoxShadow(color: ink, offset: Offset(0, 3), blurRadius: 0)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 20, color: Color(0xFFFFF6E0)),
            const SizedBox(width: 3),
            Text(
              '+${widget.xp} XP',
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontFamily: 'LilitaOne', fontSize: 18, color: ink, height: 1.1),
            ),
          ],
        ),
      ),
    );
    if (widget.reduceMotion) return sticker;
    return ScaleTransition(
      scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
      child: sticker,
    );
  }
}
