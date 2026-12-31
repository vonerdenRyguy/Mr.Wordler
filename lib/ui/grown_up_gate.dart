import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'chunky_button.dart';
import 'tokens.dart';

/// Asks a times table a small child can't answer yet, before anything with real
/// money. True when it was answered. Three wrong answers close it.
Future<bool> askGrownUp(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (_) => const GrownUpGate()) ?? false;

class GrownUpGate extends StatefulWidget {
  const GrownUpGate({super.key, this.random});
  final math.Random? random;

  @override
  State<GrownUpGate> createState() => GrownUpGateState();
}

@visibleForTesting
class GrownUpGateState extends State<GrownUpGate> {
  late final _rnd = widget.random ?? math.Random();
  late int a, b;
  String _typed = '';
  int _wrong = 0;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  // (6 to 9 times 6 to 9: always two digits.)
  void _ask() {
    a = 6 + _rnd.nextInt(4);
    b = 6 + _rnd.nextInt(4);
    _typed = '';
  }

  void _type(String digit) {
    setState(() => _typed += digit);
    if (_typed.length < 2) return;
    if (_typed == '${a * b}') return Navigator.of(context).pop(true);
    if (++_wrong == 3) return Navigator.of(context).pop(false);
    setState(_ask);
  }

  @override
  Widget build(BuildContext context) {
    Widget key(String digit) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: ChunkyButton(
                key: ValueKey('gate-$digit'),
                label: digit,
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () => _type(digit)),
          ),
        );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: BoxDecoration(
            color: WColors.card,
            border: Border.all(color: WColors.ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusHero),
            boxShadow: wLip(WSize.lipHero),
          ),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Semantics(header: true, child: Text('For grown-ups', style: WText.heading)),
              const SizedBox(height: 4),
              Text(_wrong == 0 ? 'Coins cost real money here.' : 'Not quite. Try this one.',
                  textAlign: TextAlign.center, style: WText.body),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                label: 'What is $a times $b?',
                excludeSemantics: true,
                child: Text('$a × $b = ${_typed.padRight(2, '_').split('').join(' ')}',
                    style: WText.heading.copyWith(fontSize: 30)),
              ),
              const SizedBox(height: 12),
              for (final row in const ['123', '456', '789']) Row(children: [for (final d in row.split('')) key(d)]),
              Row(children: [const Spacer(), key('0'), const Spacer()]),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('Go back', style: WText.bodyBold),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
