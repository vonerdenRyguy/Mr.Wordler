import 'dart:math' as math;
import 'dart:ui';

// What your character does with their body: waving, cheering, dancing...
//
// A move is only numbers, worked out from how many seconds it has been going.
// Nothing here draws; person_view.dart bends the arms, tilts the head and leans
// the body the way a pose says. Every move starts and ends standing still, with
// the arms down, so any move can follow any other.

/// Where an arm is. Both spots are measured from the feet, x outwards from the
/// middle (the same for both arms) and y up; a head is about 1.8 of these wide.
class ArmPose {
  const ArmPose(this.elbow, this.hand, {this.open = true, this.front = false, this.lift = 1});

  final Offset elbow, hand;

  /// An open hand, or a closed one.
  final bool open;

  /// In front of the body all the way, not out to the side.
  final bool front;

  /// 0 with the arm hanging down, 1 when it is where the move wants it.
  final double lift;

  /// An arm that hangs down, just like the standing picture's.
  static const rest = ArmPose(Offset(.58, 1.03), Offset(.655, .72), open: false, lift: 0);

  /// [k] of the way from hanging down to here.
  ArmPose from(double k) => ArmPose(
        Offset.lerp(rest.elbow, elbow, k)!,
        Offset.lerp(rest.hand, hand, k)!,
        open: open && k > .3,
        front: front,
        lift: k,
      );
}

/// Where the shoulder is, in the same measure.
const kShoulderSpot = Offset(.36, 1.26);

class PersonPose {
  const PersonPose({this.left, this.right, this.head = 0, this.lean = 0, this.hop = 0, this.squash = 1, this.shut = false});

  static const still = PersonPose();

  /// The arms on the left and right of the picture. Null hangs down.
  final ArmPose? left, right;

  /// How far the head tilts and the body leans to the right (radians).
  final double head, lean;

  /// How far off the ground.
  final double hop;

  /// Taller than 1 is stretched, less is squashed.
  final double squash;

  /// Eyes happily shut.
  final bool shut;
}

enum PersonMove {
  wave(2.9),
  cheer(2.5),
  dance(4.4),
  clap(2.6),
  stretch(3.4),
  think(3.6),
  hips(3.4),
  giggle(2.2),
  tada(2.2);

  const PersonMove(this.seconds);

  /// How long it takes, arms down again at the end.
  final double seconds;
}

/// What someone does by themselves while they stand there: one thing every nine
/// seconds, mostly waves.
const _idle = [
  PersonMove.wave,
  PersonMove.hips,
  PersonMove.stretch,
  PersonMove.wave,
  PersonMove.giggle,
  PersonMove.dance,
  PersonMove.wave,
  PersonMove.think,
  PersonMove.clap,
  PersonMove.tada,
];
const _every = 9.0, _first = 1.6;

/// The pose of someone standing around, [t] seconds in (it starts over every 90).
PersonPose idlePose(double t, {int offset = 0}) {
  final at = t % (_every * _idle.length), slot = at ~/ _every;
  return poseOf(_idle[(slot + offset) % _idle.length], at - slot * _every - _first);
}

/// The pose [s] seconds into [move]. Before it and after it they stand still.
PersonPose poseOf(PersonMove move, double s) {
  final d = move.seconds;
  if (s <= 0 || s >= d) return PersonPose.still;
  // Up quickly with a little too much swing, down softly.
  double lift(double up, double down) =>
      s < up ? _overshoot(_smooth(s / up)) : (s > d - down ? 1 - _smooth((s - d + down) / down) : 1);
  double beat(double perSecond, [double from = 0]) => math.sin((s - from) * perSecond * math.pi * 2);

  switch (move) {
    case PersonMove.wave:
      final k = lift(.5, .5);
      // The elbow stays; the lower arm swings from side to side.
      final a = .40 + .38 * beat(1.75, .3) * _smooth((s - .2) / .3);
      const elbow = Offset(.84, 1.16);
      return PersonPose(
        right: ArmPose(elbow, elbow + Offset(math.sin(a), math.cos(a)) * .46).from(k),
        head: .07 * k,
        lean: .02 * k,
      );

    case PersonMove.cheer:
      final k = lift(.45, .45), up = _hops(s - .35, .5, 3);
      final wiggle = .05 * beat(3);
      final arm = ArmPose(const Offset(.86, 1.30), Offset(1.17 + wiggle, 1.72));
      return PersonPose(
        left: arm.from(k),
        right: arm.from(k),
        hop: up * .2,
        squash: _landing(s - .35, .5, 3),
        shut: s > .3 && s < d - .5,
      );

    case PersonMove.dance:
      final k = lift(.5, .5), side = beat(.75) * k, bounce = beat(1.5).abs() * k;
      ArmPose arm(double way) {
        // One hand up while the other is down, then the other way round.
        final u = .5 + .5 * way;
        return ArmPose(
          Offset.lerp(const Offset(.82, .98), const Offset(.80, 1.26), u)!,
          Offset.lerp(const Offset(.98, .74), const Offset(1.05, 1.62), u)!,
        ).from(k);
      }
      return PersonPose(
          left: arm(-beat(.75)), right: arm(beat(.75)), head: -.07 * side, lean: .09 * side, hop: .05 * bounce, shut: k > .9 && s % 1.3 < .5);

    case PersonMove.clap:
      final k = lift(.42, .45), apart = .5 + .5 * beat(3.2);
      final arm = ArmPose(const Offset(.66, .93), Offset(.25 + .15 * apart, .97), front: true);
      return PersonPose(left: arm.from(k), right: arm.from(k), hop: .025 * (1 - apart) * k, head: .05 * beat(.8) * k);

    case PersonMove.stretch:
      final k = s < 1.1 ? _smooth(s / 1.1) : (s > d - .8 ? 1 - _smooth((s - d + .8) / .8) : 1.0);
      final sway = .03 * beat(.5);
      return PersonPose(
        left: ArmPose(const Offset(.84, 1.34), Offset(1.02 - sway, 1.80), open: false).from(k),
        right: ArmPose(const Offset(.84, 1.34), Offset(1.02 + sway, 1.80), open: false).from(k),
        squash: 1 + .045 * k,
        head: sway,
        lean: sway,
        shut: k > .5,
      );

    case PersonMove.think:
      final k = lift(.5, .5);
      return PersonPose(
        right: ArmPose(const Offset(.80, .97), Offset(.56, 1.33 + .02 * beat(1.2)), open: false, front: true).from(k),
        left: const ArmPose(Offset(.76, 1.0), Offset(.56, .76), open: false, front: true).from(k),
        head: -.08 * k + .02 * beat(.4),
      );

    case PersonMove.hips:
      final k = lift(.45, .5);
      const arm = ArmPose(Offset(.78, 1.01), Offset(.56, .76), open: false, front: true);
      return PersonPose(left: arm.from(k), right: arm.from(k), lean: .035 * beat(.6) * k, head: .06 * beat(.6) * k);

    case PersonMove.giggle:
      final k = lift(.42, .45), shake = beat(4.5) * k;
      return PersonPose(
        right: const ArmPose(Offset(.76, 1.08), Offset(.46, 1.44), front: true).from(k),
        left: const ArmPose(Offset(.68, .95), Offset(.38, .80), open: false, front: true).from(k),
        hop: .02 * shake.abs(),
        head: .05 * k + .015 * shake,
        squash: 1 + .008 * shake,
        shut: k > .6,
      );

    case PersonMove.tada:
      final k = lift(.42, .45);
      final arm = ArmPose(const Offset(.76, 1.14), Offset(1.12, 1.30 + .03 * beat(1.6)));
      return PersonPose(
          left: arm.from(k), right: arm.from(k), head: .06 * k, hop: _hops(s, .45, 1) * .1, squash: _landing(s, .45, 1));
  }
}

double _smooth(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _overshoot(double x) {
  const c = 1.2;
  final t = x - 1;
  return 1 + (c + 1) * t * t * t + c * t * t;
}

// [n] hops of [each] seconds: 0 on the ground, 1 at the top.
double _hops(double s, double each, int n) => s <= 0 || s >= each * n ? 0 : math.sin(s % each / each * math.pi);

// Stretched on the way up, squashed on landing.
double _landing(double s, double each, int n) {
  if (s <= 0 || s >= each * n + .2) return 1;
  final u = s % each / each;
  if (s >= each * n) return 1 - .05 * math.sin((s - each * n) / .2 * math.pi);
  return u < .3 && s > each ? 1 - .05 * math.sin(u / .3 * math.pi) : 1;
}
