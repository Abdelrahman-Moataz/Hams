import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'band_loader.dart';
import 'narration_timeline.dart';

/// The narrator, painted.
///
/// A real illustration rather than a figure assembled from shapes: warm, lit
/// by the lamp, sitting at the table. Only the mouth and the eyes move, and
/// both are made out of the painting itself - the lid is the painted skin
/// below the eye, the mouth is a small warm opening on the painted lips - so
/// nothing appears on the face that the painter did not put there.
class PaintedNarrator extends StatefulWidget {
  const PaintedNarrator({
    super.key,
    required this.feminine,
    required this.clipId,
    required this.timeline,
    required this.duration,
    required this.position,
    this.playing = false,
    this.animateMouth = false,
    this.debugMouthOpen,
    this.debugBlink,
  });

  final bool feminine;

  /// The narration clip this face is speaking, e.g. ar-karim-01, so the mouth
  /// can follow that clip's own loudness instead of an estimate from the text.
  final String clipId;

  final NarrationTimeline timeline;
  final Duration duration;
  final Duration position;
  final bool playing;

  /// The painted mouth overlay is kept for a day when there is a real
  /// lip-sync to drive it, but it is off: a mouth drawn on a painted face
  /// reads as pasted on, so the face stays still and the voice carries it.
  final bool animateMouth;

  /// Held fixed for renders and tests; the app leaves these null and the
  /// speech timing decides.
  final double? debugMouthOpen;
  final double? debugBlink;

  @override
  State<PaintedNarrator> createState() => _PaintedNarratorState();
}

class _PaintedNarratorState extends State<PaintedNarrator>
    with SingleTickerProviderStateMixin {

  /// Bumped on every frame so the painter alone repaints: the scene, the text
  /// and the controls do not.
  final _tick = ValueNotifier<int>(0);
  late final Ticker _ticker;
  final _clock = Stopwatch();

  final Map<String, ui.Image> _mouths = {};

  /// The painting takes a moment to decode on a cold open. A loader that shows
  /// at once flashes for a single frame when the painting is already cached,
  /// so it waits a beat before it takes the narrator's place.
  Timer? _loaderTimer;
  bool _showLoader = false;

  /// One loudness level per 50 ms of the clip, smoothed on load. Empty when
  /// the clip has no envelope, in which case the text timeline drives the
  /// mouth instead.
  List<double> _levels = const [];
  String? _requested;
  List<Color> _lids = const [];

  /// The six painted mouths, in the order the narration moves through them.
  static const _shapes = ['rest', 'B', 'C', 'D', 'E', 'F'];

  /// The last position the player reported, and when it reported it. Between
  /// reports the position is extrapolated, because on the web build the
  /// player only speaks up five times a second and a mouth that steps five
  /// times a second looks broken.
  Duration _anchor = Duration.zero;
  Duration _anchorAt = Duration.zero;

  @override
  void initState() {
    super.initState();
    _anchor = widget.position;
    _clock.start();
    _load();
    _loaderTimer = Timer(const Duration(milliseconds: 280), () {
      if (mounted && _mouths.isEmpty) setState(() => _showLoader = true);
    });
    // The face only moves while the story does: a still face needs no frames,
    // and a ticker that runs on a paused story keeps the phone awake.
    _ticker = createTicker((_) => _tick.value++);
    if (widget.playing) _ticker.start();
  }

  @override
  void didUpdateWidget(PaintedNarrator old) {
    super.didUpdateWidget(old);
    if (old.feminine != widget.feminine) _load();
    if (widget.position != old.position) {
      final estimate = _estimate();
      final drift = (widget.position - estimate).inMilliseconds.abs();
      // Small corrections are the player and the clock disagreeing by a few
      // frames; chasing them would make the mouth jitter. Only a real jump -
      // a seek, a pause, a track change - moves the anchor.
      if (drift > 160) {
        _anchor = widget.position;
        _anchorAt = _clock.elapsed;
      }
    }
    if (widget.playing != old.playing) {
      if (widget.playing) {
        _anchor = widget.position;
        _anchorAt = _clock.elapsed;
        if (!_ticker.isActive) _ticker.start();
      } else if (_ticker.isActive) {
        _ticker.stop();
      }
    }
  }

  @override
  void dispose() {
    _loaderTimer?.cancel();
    _ticker.dispose();
    _tick.dispose();
    for (final image in _mouths.values) {
      image.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final who = widget.feminine ? 'woman' : 'man';
    if (_requested == who) return;
    _requested = who;
    try {
      final loaded = <String, ui.Image>{};
      for (final shape in _shapes) {
        loaded[shape] =
            await _decode('assets/storyteller/mouths/$who-$shape.webp');
      }
      final image = loaded['rest'];
      if (image == null) {
        // Without the resting mouth there is no face to paint: leave the
        // loader in place rather than painting nothing at all.
        for (final i in loaded.values) {
          i.dispose();
        }
        return;
      }
      List<double> levels = const [];
      try {
        final data = await rootBundle.load('assets/envelopes/${widget.clipId}.env');
        final bytes = data.buffer.asUint8List();
        // A calm face: a quick attack and a slow release, then the clip's own
        // quiet and loud marks as the scale, so a hot clip and a soft one open
        // the mouth alike instead of one of them sitting wide open.
        final smoothed = <double>[];
        var acc = 0.0;
        for (final byte in bytes) {
          final k = byte > acc ? .22 : .055;
          acc += (byte - acc) * k;
          smoothed.add(acc);
        }
        final sorted = [...smoothed]..sort();
        final lo = sorted[(sorted.length * .10).floor().clamp(0, sorted.length - 1)];
        final hi = sorted[(sorted.length * .90).floor().clamp(0, sorted.length - 1)];
        final span = hi - lo;
        levels = span < 6
            ? List<double>.filled(smoothed.length, 0)
            : [for (final v in smoothed) ((v - lo) / span).clamp(0.0, 1.0)];
      } catch (_) {
        // No envelope for this clip: the timeline estimate carries it.
      }
      // Loaded through the engine's own asset pipeline rather than by hand:
      // rootBundle + instantiateImageCodec works on mobile but leaves the web
      // build with no image at all, and the narrator then paints nothing.
      if (!mounted || _requested != who) {
        for (final i in loaded.values) {
          i.dispose();
        }
        return;
      }
      // The lids are a nicety; the painting must show even if sampling fails.
      List<Color> lids = const [];
      try {
        lids = await _sampleLids(image, _Face.of(widget.feminine));
      } catch (error, stack) {
        debugPrint('PaintedNarrator: lid sampling failed: $error');
        debugPrintStack(stackTrace: stack);
      }
      if (!mounted || _requested != who) {
        for (final i in loaded.values) {
          i.dispose();
        }
        return;
      }
      _loaderTimer?.cancel();
      setState(() {
        _showLoader = false;
        for (final i in _mouths.values) {
          i.dispose();
        }
        _mouths
          ..clear()
          ..addAll(loaded);
        _lids = lids;
        _levels = levels;
      });
    } catch (error, stack) {
      debugPrint('PaintedNarrator: could not load the mouths: $error');
      debugPrintStack(stackTrace: stack);
    }
  }

  Future<ui.Image> _decode(String asset) {
    final completer = Completer<ui.Image>();
    final resolved = AssetImage(asset).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) completer.complete(info.image.clone());
        resolved.removeListener(listener);
      },
      onError: (error, stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
        resolved.removeListener(listener);
      },
    );
    resolved.addListener(listener);
    return completer.future;
  }

  /// The colour of the skin around each eye, sampled on the rim just outside
  /// it: a lid painted in that colour has nothing to stand out against.
  Future<List<Color>> _sampleLids(ui.Image image, _Face face) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return const [];
    Color rim(Offset eye) {
      var r = 0, g = 0, b = 0, n = 0;
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        final x = (eye.dx + math.cos(a) * 44).round();
        final y = (eye.dy + math.sin(a) * 30).round();
        if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
        final p = (y * image.width + x) * 4;
        r += data.getUint8(p);
        g += data.getUint8(p + 1);
        b += data.getUint8(p + 2);
        n++;
      }
      if (n == 0) return const Color(0xFF9C6242);
      return Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n);
    }

    return [rim(face.leftEye), rim(face.rightEye)];
  }

  Duration _estimate() {
    if (!widget.playing) return widget.position;
    final running = _anchor + (_clock.elapsed - _anchorAt);
    return running > widget.duration ? widget.duration : running;
  }

  @override
  Widget build(BuildContext context) {
    if (_mouths.isEmpty) {
      return _showLoader ? const BandLoader() : const SizedBox.expand();
    }
    return CustomPaint(
      painter: _FacePainter(
        repaint: _tick,
        images: _mouths,
        levels: _levels,
        feminine: widget.feminine,
        lids: _lids,
        timeline: widget.timeline,
        duration: widget.duration,
        position: _estimate,
        stamp: widget.position,
        animateMouth: widget.animateMouth,
        debugMouthOpen: widget.debugMouthOpen,
        debugBlink: widget.debugBlink,
      ),
      size: Size.infinite,
    );
  }
}

/// Where the painted features sit, in the 640 x 640 painting.
class _Face {
  const _Face(this.leftEye, this.rightEye, this.mouth, this.tilt,
      this.mouthWidth, this.mouthHeight, this.mouthColour);

  final Offset leftEye;
  final Offset rightEye;
  final Offset mouth;

  /// How much the painted smile rises toward the viewer's right, in radians.
  final double tilt;

  /// Half the width and the fully open height of the painted lips, so the
  /// opening never grows past the mouth the painter drew.
  final double mouthWidth;
  final double mouthHeight;
  final Color mouthColour;

  static const _man = _Face(Offset(250, 216), Offset(345, 185),
      Offset(305, 283), -.13, 36, 9.5, Color(0xF03A1409));
  static const _woman = _Face(Offset(262, 262), Offset(375, 228),
      Offset(366, 312), -.30, 29, 7, Color(0xE65A2116));

  static _Face of(bool feminine) => feminine ? _woman : _man;
}

class _FacePainter extends CustomPainter {
  _FacePainter({
    required Listenable repaint,
    required this.images,
    required this.levels,
    required this.feminine,
    required this.lids,
    required this.timeline,
    required this.duration,
    required this.position,
    required this.stamp,
    required this.animateMouth,
    this.debugMouthOpen,
    this.debugBlink,
  }) : super(repaint: repaint);

  final Map<String, ui.Image> images;
  final List<double> levels;
  final bool feminine;
  final List<Color> lids;
  final NarrationTimeline timeline;
  final Duration duration;
  final Duration Function() position;

  /// The player's own last reported position, so a rebuild that only moves
  /// the narration along still repaints the face.
  final Duration stamp;
  final bool animateMouth;
  final double? debugMouthOpen;
  final double? debugBlink;

  /// The mouth the narration is on, as one of the six painted shapes. The
  /// open shapes are chosen by how far the jaw is down and the round ones by
  /// how narrow the opening is, which is what the timeline already knows.
  /// The shape the clip's own loudness is asking for. The open shapes are
  /// varied by a cheap hash of the position so a run of stressed syllables
  /// does not repeat one shape.
  static String shapeFromLevel(double level, int index) {
    // Three shapes, not five: shut, half open, open. The level is already
    // smoothed and scaled to this clip, so the face settles instead of
    // chasing every syllable peak.
    if (level < .30) return 'rest';
    if (level < .65) return 'C';
    return 'E';
  }

  static String shapeFor(double open, double width) {
    if (open < .08) return 'rest';
    if (open < .22) return width < .35 ? 'F' : 'B';
    if (open < .5) return width < .4 ? 'E' : 'C';
    return 'D';
  }

  // The crossfade: the last shape and when it started, so a change of mouth
  // is a short blend rather than a snap.
  String _shown = 'rest';
  String? _leaving;
  Duration _leavingAt = Duration.zero;
  Duration _shownAt = Duration.zero;

  /// A bedtime face, not a lip-sync: the mouth changes about twice a second,
  /// holds each shape for a third of a second, and crosses over slowly, so it
  /// reads as calm speech rather than a mouth tracking every peak.
  static const _fade = Duration(milliseconds: 180);
  static const _hold = Duration(milliseconds: 340);

  @override
  void paint(Canvas canvas, Size size) {
    final at = position();
    final frame = timeline.at(at, duration);
    final open = debugMouthOpen ?? frame?.mouthOpen ?? 0;
    final width = frame?.mouthWidth ?? .5;
    final String wanted;
    if (levels.isNotEmpty) {
      final index = at.inMilliseconds ~/ 50;
      final level = index >= 0 && index < levels.length ? levels[index] : 0.0;
      wanted = shapeFromLevel(level, index);
    } else {
      wanted = shapeFor(open, width);
    }
    final shape = images.containsKey(wanted) ? wanted : 'rest';
    if (shape != _shown && at - _shownAt >= _hold) {
      _leaving = _shown;
      _shown = shape;
      _leavingAt = at;
      _shownAt = at;
    }
    final current = images[_shown] ?? images['rest'];
    if (current == null) return;
    final leaving = _leaving == null ? null : images[_leaving!];
    final mix = leaving == null
        ? 1.0
        : ((at - _leavingAt).inMilliseconds / _fade.inMilliseconds)
            .clamp(0.0, 1.0);

    final iw = current.width.toDouble();
    final ih = current.height.toDouble();
    final fitted = applyBoxFit(BoxFit.cover, Size(iw, ih), size);
    final box =
        Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    final scale = box.width / iw;

    if (leaving != null && mix < 1) {
      canvas.drawImageRect(leaving, Rect.fromLTWH(0, 0, iw, ih), box,
          Paint()..filterQuality = FilterQuality.medium);
    }
    canvas.drawImageRect(
        current,
        Rect.fromLTWH(0, 0, iw, ih),
        box,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromARGB((255 * mix).round(), 255, 255, 255));

    final face = _Face.of(feminine);
    final seconds = at.inMicroseconds / 1000000;
    _paintLampLight(canvas, seconds, box, scale, size);

    // The drawn lid is out: it read as a black shape laid over the eye. Until
    // a painted closed eye holds at band size there is no blink at all.
    final blink = debugBlink ?? 0.0;

    if (blink > .02) {
      _paintBlink(canvas, face.leftEye, lids.isEmpty ? null : lids[0], blink,
          box, scale);
      _paintBlink(canvas, face.rightEye, lids.length < 2 ? null : lids[1],
          blink, box, scale);
    }
  }

  /// Blinks at uneven gaps - three to eight seconds apart - closed for a
  /// third of a second and eased at both ends, so it reads as breathing
  /// rather than a metronome or a twitch.
  static const _blinkLength = .40;

  static final List<double> _blinkStarts = () {
    final starts = <double>[];
    var t = 2.4;
    var seed = 1337;
    while (t < 7200) {
      starts.add(t);
      seed = (seed * 1103515245 + 12345) & 0x3fffffff;
      t += 3.2 + (seed >> 9) % 1000 / 1000 * 4.4;
    }
    return starts;
  }();

  static double _blinkAt(double seconds) {
    var lo = 0, hi = _blinkStarts.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (_blinkStarts[mid] <= seconds) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    if (found < 0) return 0;
    final u = (seconds - _blinkStarts[found]) / _blinkLength;
    if (u < 0 || u > 1) return 0;
    return math.sin(math.pi * u);
  }

  /// The lamp breathes: its light widens and fades on a slow cycle and slides
  /// a couple of pixels with it, so the frame is alive without anything in it
  /// moving.
  void _paintLampLight(Canvas canvas, double seconds, Rect box, double scale,
      Size size) {
    const period = 19.0;
    final breath = .5 + .5 * math.sin(seconds * 2 * math.pi / period);
    final drift = Offset(
      2.4 * math.sin(seconds * 2 * math.pi / 27),
      1.6 * math.sin(seconds * 2 * math.pi / 33 + 1.1),
    );
    final lamp = _toWidget(
            Rect.fromCenter(
                center: const Offset(128, 345), width: 1, height: 1),
            box,
            scale)
        .center;
    final centre = lamp + drift * scale;
    final radius = 240 * scale;
    canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 176, 92, .05 + .045 * breath),
              Color.fromRGBO(255, 168, 84, .02 + .02 * breath),
              const Color.fromRGBO(255, 168, 84, 0),
            ],
            stops: const [0, .45, 1],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)));
    // A whisper of warmth over the whole frame with the same breath.
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..color = Color.fromRGBO(255, 186, 120, .012 + .018 * breath));
  }

  Rect _toWidget(Rect rect, Rect box, double scale) => Rect.fromLTWH(
      box.left + rect.left * scale,
      box.top + rect.top * scale,
      rect.width * scale,
      rect.height * scale);

  /// A blink is the shadow of the lid coming down, not a patch of skin laid
  /// over the eye: a soft darkening of the eye itself and a faint crease that
  /// settles into the middle. At phone size that is all an eye closing is.
  void _paintBlink(Canvas canvas, Offset eye, Color? skin, double blink,
      Rect box, double scale) {
    final lid = blink.clamp(0.0, 1.0);
    if (lid <= .01) return;
    final oval = Rect.fromCenter(center: eye, width: 52, height: 34);
    final widgetOval = _toWidget(oval, box, scale);
    canvas.drawOval(
        widgetOval,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -.15),
            radius: .9,
            colors: [
              Color.fromRGBO(44, 17, 9, .95 * lid),
              Color.fromRGBO(52, 22, 12, .78 * lid),
              Color.fromRGBO(58, 26, 14, 0),
            ],
            stops: const [0, .58, 1],
          ).createShader(widgetOval));
    // The crease of the closed lid, coming down into the middle of the eye.
    final lineY = eye.dy - 12 + 22 * lid;
    canvas.drawOval(
        _toWidget(
            Rect.fromCenter(
                center: Offset(eye.dx, lineY), width: 36, height: 6),
            box,
            scale),
        Paint()
          ..color = Color.fromRGBO(30, 10, 5, .44 * lid)
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, math.max(.5, 1.1 * scale)));
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.images != images ||
      old.feminine != feminine ||
      old.lids != lids ||
      old.timeline != timeline ||
      old.stamp != stamp ||
      old.animateMouth != animateMouth ||
      old.debugMouthOpen != debugMouthOpen ||
      old.debugBlink != debugBlink;
}
