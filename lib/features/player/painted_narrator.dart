import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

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
    required this.timeline,
    required this.duration,
    required this.position,
    this.playing = false,
    this.debugMouthOpen,
    this.debugBlink,
  });

  final bool feminine;
  final NarrationTimeline timeline;
  final Duration duration;
  final Duration position;
  final bool playing;

  /// Held fixed for renders and tests; the app leaves these null and the
  /// speech timing decides.
  final double? debugMouthOpen;
  final double? debugBlink;

  @override
  State<PaintedNarrator> createState() => _PaintedNarratorState();
}

class _PaintedNarratorState extends State<PaintedNarrator>
    with SingleTickerProviderStateMixin {
  static const _manAsset = 'assets/storyteller/narrator-man.webp';
  static const _womanAsset = 'assets/storyteller/narrator-woman.webp';

  /// Bumped on every frame so the painter alone repaints: the scene, the text
  /// and the controls do not.
  final _tick = ValueNotifier<int>(0);
  late final Ticker _ticker;
  final _clock = Stopwatch();

  ui.Image? _image;
  String? _requested;
  List<Color> _lids = const [];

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
    _ticker = createTicker((_) => _tick.value++)..start();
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
    _ticker.dispose();
    _tick.dispose();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final asset = widget.feminine ? _womanAsset : _manAsset;
    if (_requested == asset) return;
    _requested = asset;
    final bytes = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final lids = await _sampleLids(image, _Face.of(widget.feminine));
    if (!mounted || _requested != asset) {
      image.dispose();
      return;
    }
    setState(() {
      _image?.dispose();
      _image = image;
      _lids = lids;
    });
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
    final image = _image;
    if (image == null) return const SizedBox.expand();
    return CustomPaint(
      painter: _FacePainter(
        repaint: _tick,
        image: image,
        feminine: widget.feminine,
        lids: _lids,
        timeline: widget.timeline,
        duration: widget.duration,
        position: _estimate,
        stamp: widget.position,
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
    required this.image,
    required this.feminine,
    required this.lids,
    required this.timeline,
    required this.duration,
    required this.position,
    required this.stamp,
    this.debugMouthOpen,
    this.debugBlink,
  }) : super(repaint: repaint);

  final ui.Image image;
  final bool feminine;
  final List<Color> lids;
  final NarrationTimeline timeline;
  final Duration duration;
  final Duration Function() position;

  /// The player's own last reported position, so a rebuild that only moves
  /// the narration along still repaints the face.
  final Duration stamp;
  final double? debugMouthOpen;
  final double? debugBlink;

  @override
  void paint(Canvas canvas, Size size) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    final fitted = applyBoxFit(BoxFit.cover, Size(iw, ih), size);
    final box =
        Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    final scale = box.width / iw;

    canvas.drawImageRect(image, Rect.fromLTWH(0, 0, iw, ih), box,
        Paint()..filterQuality = FilterQuality.medium);

    final face = _Face.of(feminine);
    final at = position();
    final frame = timeline.at(at, duration);
    final mouth = debugMouthOpen ?? frame?.mouthOpen ?? 0;
    final seconds = at.inMicroseconds / 1000000;
    final blink = debugBlink ?? _blinkAt(seconds);

    if (blink > .02) {
      _paintBlink(canvas, face.leftEye, lids.isEmpty ? null : lids[0], blink,
          box, scale);
      _paintBlink(canvas, face.rightEye, lids.length < 2 ? null : lids[1],
          blink, box, scale);
    }
    if (mouth > .06) {
      _paintMouth(canvas, face, mouth, box, scale);
    }
  }

  /// One calm blink every five and a half seconds, closed for a quarter of a
  /// second, eased at both ends so the lid never snaps.
  static double _blinkAt(double seconds) {
    const period = 5.6;
    const length = .26;
    final phase = seconds % period;
    if (phase > length) return 0;
    return math.sin(phase / length * math.pi);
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
    final oval = Rect.fromCenter(center: eye, width: 60, height: 40);
    final widgetOval = _toWidget(oval, box, scale);
    canvas.drawOval(
        widgetOval,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -.15),
            radius: .9,
            colors: [
              Color.fromRGBO(52, 22, 12, .70 * lid),
              Color.fromRGBO(58, 26, 14, .52 * lid),
              Color.fromRGBO(58, 26, 14, 0),
            ],
            stops: const [0, .58, 1],
          ).createShader(widgetOval));
    // The crease of the closed lid, coming down into the middle of the eye.
    final lineY = eye.dy - 12 + 22 * lid;
    canvas.drawOval(
        _toWidget(
            Rect.fromCenter(
                center: Offset(eye.dx, lineY), width: 40, height: 6),
            box,
            scale),
        Paint()
          ..color = Color.fromRGBO(34, 12, 6, .34 * lid)
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, math.max(.5, 1.1 * scale)));
  }

  /// The mouth is a small warm opening on the painted lips, not a black hole.
  void _paintMouth(Canvas canvas, _Face face, double open, Rect box,
      double scale) {
    final amount = open.clamp(0.0, 1.0);
    final mouth = face.mouth;
    final halfWidth = face.mouthWidth;
    final halfHeight = .8 + (face.mouthHeight - .8) * amount;
    final centre = Offset(mouth.dx, mouth.dy - 1 + halfHeight * .25);
    final shape = _toWidget(
        Rect.fromCenter(
            center: centre, width: halfWidth * 2, height: halfHeight * 2),
        box,
        scale);
    canvas.save();
    canvas.translate(shape.center.dx, shape.center.dy);
    // The painted smile rises toward his left; the opening follows it.
    canvas.rotate(face.tilt);
    canvas.translate(-shape.center.dx, -shape.center.dy);
    canvas.drawOval(
        shape,
        Paint()
          ..color = face.mouthColour
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, math.max(.5, .9 * scale)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.image != image ||
      old.feminine != feminine ||
      old.lids != lids ||
      old.timeline != timeline ||
      old.stamp != stamp ||
      old.debugMouthOpen != debugMouthOpen ||
      old.debugBlink != debugBlink;
}
