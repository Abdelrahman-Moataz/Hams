import 'dart:math' as math;

import 'narration_timeline.dart';

/// What the storyteller's body is doing at one instant.
///
/// Every field is already eased and small: the drawing multiplies each one by
/// a distance in its own units. Nothing here knows about pixels, so the
/// performance can be tested on its own.
class StorytellerPose {
  const StorytellerPose({
    this.breathe = .5,
    this.sway = 0,
    this.lean = 0,
    this.headTilt = 0,
    this.headTurn = 0,
    this.nod = 0,
    this.eyes = 0,
    this.browLift = 0,
    this.mouthOpen = 0,
    this.mouthWidth = 0,
    this.gesture = 0,
    this.gestureSide = 1,
    this.handLift = 0,
    this.elbowLift = 0,
    this.handSide = 1,
    this.wrist = 0,
    this.restHand = .5,
    this.fingerCurl = .5,
  });

  /// Chest rise, 0 empty to 1 full.
  final double breathe;

  /// Weight from one side to the other, -1 to 1.
  final double sway;

  /// Forward (+) or back (-), -1 to 1.
  final double lean;

  /// Ear toward the shoulder, -1 to 1.
  final double headTilt;

  /// Head turned toward the listener, -1 to 1.
  final double headTurn;

  /// Chin down, -1 to 1.
  final double nod;

  /// 0 closed, 1 open.
  final double eyes;

  /// 0 to 1.
  final double browLift;

  /// 0 closed, 1 wide.
  final double mouthOpen;

  /// 0 round, 1 wide.
  final double mouthWidth;

  /// How far into a gesture the figure is, 0 to 1.
  final double gesture;

  /// Which shoulder leads the gesture: -1 left, +1 right.
  final double gestureSide;

  /// How far the telling hand is raised above the table, 0 to 1.
  final double handLift;

  /// How far the elbow has come up. It leads the hand: the arm folds at the
  /// elbow first and the hand arrives a moment later, the way a real arm
  /// moves rather than a shape on a string.
  final double elbowLift;

  /// Which hand tells: -1 left, +1 right. Follows [gestureSide].
  final double handSide;

  /// Wrist turned palm-up (+) or palm-down (-) on the raised hand.
  final double wrist;

  /// The hand resting on the table, 0 to 1 with the breath.
  final double restHand;

  /// How curled the fingers are: 0 open and telling, 1 relaxed on the table.
  final double fingerCurl;

  @override
  String toString() => 'StorytellerPose(breathe: $breathe, sway: $sway, '
      'lean: $lean, headTilt: $headTilt, headTurn: $headTurn, nod: $nod, '
      'eyes: $eyes, browLift: $browLift, mouthOpen: $mouthOpen, '
      'mouthWidth: $mouthWidth, gesture: $gesture, '
      'gestureSide: $gestureSide, handLift: $handLift, '
      'elbowLift: $elbowLift, handSide: $handSide, '
      'wrist: $wrist, restHand: $restHand)';
}

/// Turns the narration into movement: a slow breath that never stops, a nod
/// that rides on the words, and one gesture per phrase so the telling has
/// shape without becoming a performance.
///
/// Pure and deterministic: the same clock and frame always give the same
/// pose, which is what makes it testable and repeatable on a rewatch.
class StorytellerPerformance {
  const StorytellerPerformance();

  /// Seconds of a paragraph between one gesture and the next.
  static const double phrase = 6.6;

  /// Blinks per second while speaking, and how long each one lasts.
  static const double _blinkPeriod = 4.3;

  static StorytellerPose pose({
    required double clock,
    required bool talking,
    NarrationFrame? frame,
    required int paragraph,
    required double sinceParagraph,
  }) {
    final breathePeriod = talking ? 4.6 : 6.4;
    final breathe = .5 + .5 * math.sin(_turn(clock, breathePeriod));
    final sway = math.sin(_turn(clock, 13.5)) * (talking ? 1.0 : .5);
    final energy = talking ? (frame?.mouthOpen ?? .45) : 0.0;
    final question = talking ? (frame?.browLift ?? 0) : 0.0;

    var lean = 0.0;
    var headTilt = 0.0;
    var headTurn = 0.0;
    var nod = 0.0;
    var gesture = 0.0;
    var gestureSide = 1.0;
    var elbow = 0.0;
    var hand = 0.0;
    var wristExtra = 0.0;

    if (talking) {
      // Words carry the chin; the head drifts a little on its own.
      nod = .30 * energy + .05 * math.sin(_turn(clock, 3.1));
      headTurn = .10 * math.sin(_turn(clock, 17.0));
      headTilt = .06 * math.sin(_turn(clock, 11.0));

      // A question lifts the brows and turns the head up and aside.
      nod -= .28 * question;
      headTilt -= .50 * question;
      headTurn += .22 * question;

      final index = (sinceParagraph / phrase).floor();
      final local = sinceParagraph - index * phrase;
      final seed = _seed(paragraph * 13 + index);
      // Four kinds of gesture, and which one a phrase gets comes from the
      // phrase itself, so the telling does not repeat one movement: an open
      // hand that stays up, a small beat near the table, a sweep across the
      // body, and a short tap. Each has its own height, length and travel.
      final kind = (seed * 4).floor().clamp(0, 3);
      final amp = const [1.0, .58, .82, .40][kind];
      final rise = const [.72, .30, .48, .22][kind] + .22 * seed;
      final hold = const [1.15, .30, .80, .18][kind] + .45 * seed;
      final fall = const [1.10, .55, .85, .35][kind];
      final envelope = _envelope(local, .55, rise, hold, fall);
      // Each joint a little later than the one before it: shoulder, elbow,
      // hand. About 120 ms apart, which is what makes the arm read as an arm.
      elbow = _envelope(local - .12, .55, rise, hold, fall);
      hand = _envelope(local - .20, .55, rise, hold, fall);
      if (envelope > 0) {
        gesture = envelope * amp * (.86 + .14 * seed);
        gestureSide = (paragraph + index).isOdd ? -1.0 : 1.0;
        lean += (kind == 2 ? .30 : .55) * envelope * amp;
        headTurn += gestureSide * (kind == 2 ? .80 : .55) * envelope * amp;
        headTilt += .22 * envelope * amp;
        // The sweep carries the hand sideways as well as up.
        if (kind == 2) {
          wristExtra = .30 * math.sin(local * 2.1) * envelope;
        }
      }
    } else {
      // Resting: the chin settles, the head drifts, nothing is asked of it.
      nod = .30 + .05 * math.sin(_turn(clock, 7.4));
      headTilt = .10 * math.sin(_turn(clock, 9.1));
    }

    final eyes = talking
        ? (frame?.eyeOpen ?? 1) * (1 - _blink(clock))
        : 0.0;

    var mouthOpen = 0.0;
    var mouthWidth = 0.0;
    if (talking) {
      if (frame != null) {
        mouthOpen = frame.mouthOpen;
        mouthWidth = frame.mouthWidth;
      } else {
        // No timing from the player: keep the old free-running mouth.
        final wave = .65 * math.sin(clock * 3) + .35 * math.sin(clock * 5 + .4);
        mouthOpen = (.55 + .35 * wave).clamp(0.0, 1.0);
        mouthWidth = (.55 + .20 * wave).clamp(0.0, 1.0);
      }
    }

    // The hand carries the gesture the shoulder starts. It rises with the
    // envelope and turns a little as the phrase goes on, so the telling is
    // not all in the body. When nothing is being told it rests on the table.
    final handLift = talking ? hand : 0.0;
    final elbowLift = talking ? elbow : 0.0;
    final wrist = (handLift > .02 ? math.sin(clock * 2.2) * .5 * handLift : 0.0) +
        wristExtra;
    final restHand = talking ? .35 + .65 * breathe : .30 + .70 * breathe;

    return StorytellerPose(
      breathe: breathe,
      sway: sway,
      lean: lean,
      headTilt: headTilt,
      headTurn: headTurn,
      nod: nod,
      eyes: eyes.clamp(0.0, 1.0),
      browLift: question,
      mouthOpen: mouthOpen.clamp(0.0, 1.0),
      mouthWidth: mouthWidth.clamp(0.0, 1.0),
      gesture: gesture,
      gestureSide: gestureSide,
      handLift: handLift,
      elbowLift: elbowLift,
      handSide: gestureSide,
      wrist: wrist,
      restHand: restHand,
      fingerCurl: .62 - .50 * handLift,
    );
  }

  static double _turn(double clock, double period) =>
      2 * math.pi * clock / period;

  /// One blink, then a long open-eyed stretch.
  static double _blink(double clock) {
    final local = clock % _blinkPeriod;
    return _envelope(local, 0, .055, .015, .10);
  }

  /// 0 before [start], eased up over [rise], held, eased down over [fall].
  static double _envelope(double t, double start, double rise, double hold,
      double fall) {
    if (t < start) return 0;
    final local = t - start;
    if (local < rise) return _ease(local / rise);
    if (local < rise + hold) return 1;
    if (local < rise + hold + fall) {
      return 1 - _ease((local - rise - hold) / fall);
    }
    return 0;
  }

  static double _ease(double t) {
    final x = t.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// A stable 0..1 from an integer: varied between phrases, identical on
  /// every run.
  static double _seed(int n) {
    final x = math.sin(n * 12.9898 + 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }
}
