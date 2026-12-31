import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../players/players.dart';
import 'family_online_screens.dart' show currentMemberInfo;

// Asking the player holding the phone for their name. It is what everyone in
// the family sees at their dock, so a new player can't leave it out.

/// Asks for a name and saves it, for the family too. Answers with the new
/// name, or null when nothing changed. [must]: there is no way round it.
Future<String?> askMyName(BuildContext context, WidgetRef ref, {bool must = false}) async {
  final players = ref.read(playersProvider.notifier);
  final me = ref.read(playersProvider).current;
  final clean = await showDialog<String>(
    context: context,
    barrierDismissible: !must,
    builder: (_) => _NameDialog(now: isDefaultPlayerName(me.name) ? '' : me.name, must: must),
  );
  if (clean == null || clean == me.name || !context.mounted) return null;
  await players.update(me.id, name: clean);
  if (!context.mounted) return clean;
  if (ref.read(familyOnlineProvider).family != null) {
    await ref.read(familyOnlineProvider.notifier).syncMe(currentMemberInfo(ref));
  }
  return clean;
}

/// Makes sure the player has a name before a family gets to see them.
Future<void> makeSureOfMyName(BuildContext context, WidgetRef ref) async {
  if (isDefaultPlayerName(ref.read(playersProvider).current.name)) await askMyName(context, ref, must: true);
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.now, required this.must});

  final String now;
  final bool must;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.now);

  // Null while it is no name yet ("Me" would say nothing at your dock).
  String? get _clean {
    final name = _text.text.trim();
    return isDefaultPlayerName(name) ? null : name;
  }

  void _save() {
    if (_clean case final name?) Navigator.of(context).pop(name);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !widget.must,
        child: AlertDialog(
          title: Text(widget.must ? "What's your name?" : 'Your name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.must) const Text('It shows at your dock, so your family can find you.'),
              TextField(
                key: const ValueKey('me-name-field'),
                controller: _text,
                autofocus: true,
                maxLength: 12,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(hintText: 'First name'),
                onChanged: (_) => setState(() {}),
                onEditingComplete: _save,
              ),
            ],
          ),
          actions: [
            if (!widget.must) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            TextButton(
              key: const ValueKey('me-name-save'),
              onPressed: _clean == null ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      );
}
