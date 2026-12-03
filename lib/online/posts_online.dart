import '../fair/picture_post.dart';

// Picture Post between members of an online family (spec-30), as saved at
// families/{fid}/posts/{id}. Flat fields, so firebase/firestore.rules can check
// them: who, the word, the six offered pictures, the one or two sent and the
// letters never change; the speller adds tries. Nothing typed, no names.

/// Finished posts are tidied away after this long.
const Duration kPostKeep = Duration(days: 7);

/// `uidA_uidB_n` with the two uids sorted, so both phones name the n-th post
/// between them the same way (in either direction).
String onlinePostId(String uid1, String uid2, int n) {
  final pair = [uid1, uid2]..sort();
  return '${pair[0]}_${pair[1]}_$n';
}

/// The number at the end of a post id (0 if there isn't one).
int onlinePostNumber(String id) => int.tryParse(id.split('_').last) ?? 0;

class OnlinePost {
  const OnlinePost({required this.post, this.movedAt = 0});

  final Post post;

  /// Last change, ms since 1970 (server time).
  final int movedAt;

  String get id => post.id;
  String get from => post.from;
  String get to => post.to;
  bool has(String uid) => uid == from || uid == to;
  String partnerOf(String uid) => uid == from ? to : from;

  /// The sender's Mr. W may spell it for the person who has been quiet
  /// [kMrWHelpsAfter] or has left the family.
  bool mrWCanHelp(String me, DateTime now, {required bool partnerInFamily}) =>
      post.isSent &&
      !post.done &&
      post.from == me &&
      (!partnerInFamily || now.millisecondsSinceEpoch - movedAt >= kPostHelpAfterHours * 3600 * 1000);

  OnlinePost withMoved(int at) => OnlinePost(post: post, movedAt: at);

  /// Without movedAt, which the server sets.
  Map<String, Object?> toData() => {
        'from': post.from,
        'to': post.to,
        'owners': [post.from, post.to],
        'word': post.word,
        'offered': post.offered,
        'sent': post.sent,
        'letters': post.letters,
        'tries': post.tries,
        'hintUsed': post.hintUsed,
        'done': post.done,
        'spelled': post.spelled,
      };

  static final _word = RegExp(r'^[A-Z]{3,7}$');
  static final _letters = RegExp(r'^[A-Z]{3,13}$');

  /// Null for anything that doesn't add up (the phone shows nothing for it).
  static OnlinePost? fromData(String id, Map<String, Object?> d, {int? movedAt}) {
    final from = d['from'], to = d['to'], word = d['word'], letters = d['letters'];
    final offered = d['offered'], sent = d['sent'], tries = d['tries'];
    if (from is! String || to is! String || word is! String || letters is! String) return null;
    if (offered is! List || sent is! List || tries is! int) return null;
    if (!_word.hasMatch(word) || !_letters.hasMatch(letters)) return null;
    if (offered.length != kPostOffered || sent.isEmpty || sent.length > kPostMaxSent) return null;
    if (tries < 0 || tries > kPostTries) return null;
    return OnlinePost(
      post: Post(
        id: id,
        from: from,
        to: to,
        word: word,
        offered: [for (final o in offered) o as String],
        sent: [for (final s in sent) s as String],
        letters: letters,
        tries: tries,
        hintUsed: d['hintUsed'] == true,
        done: d['done'] == true,
        spelled: d['spelled'] == true,
      ),
      movedAt: movedAt ?? (d['movedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
