import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A faint mandala turning slowly behind the home header.
///
/// Painted rather than shipped as an asset: it is a few arcs and circles,
/// it tints itself from the theme so it works in both light and dark, and
/// it costs nothing to download.
///
/// ## How it spins without costing anything
///
/// The pattern is painted ONCE inside a [RepaintBoundary] and the rotation
/// is a transform on the resulting layer. Rotating inside the painter
/// instead would re-run the paint every frame, forever, on a screen people
/// leave open — and a good share of this app's users are on cheap phones.
/// This way the raster is reused and the compositor does the work.
///
/// It is also a square widget positioned over the band, not a full-bleed
/// canvas with an off-centre pattern: rotating the latter would swing the
/// mandala around the band's centre like an orbit rather than turning it
/// in place.
///
/// It is sized to fit the height it is given, so the whole ring shows.
/// Earlier versions were far larger than the band and only an arc landed
/// inside it — which, once it started turning, made the cut-off top and
/// bottom obvious rather than decorative.
class MandalaBackdrop extends StatefulWidget {
  const MandalaBackdrop({
    super.key,
    required this.color,
    this.petals = 18,
    this.period = const Duration(seconds: 80),
    this.heightFraction = 0.9,
    this.rightInset = 18,
    this.topInset = 0,
    this.showInnerCircle = true,
  });

  final Color color;
  final int petals;

  /// Whether to draw the innermost ring, at 0.30 of the radius.
  ///
  /// Turned off when something is placed in the middle of the mandala —
  /// the pocket lock puts the clock there, and that ring would otherwise
  /// cut straight through the digits. The ring at 0.52 then reads as the
  /// edge of a clear centre rather than one circle inside another.
  final bool showInnerCircle;

  /// How much of the available height the ring takes. Below 1 so there is
  /// a little clearance above and below it rather than the circle touching
  /// both edges.
  final double heightFraction;

  /// Clearance between the ring and the right edge.
  final double rightInset;

  /// Height at the top to leave out of the centring — the status bar.
  final double topInset;

  /// One full turn. Slow on purpose — this sits behind a greeting someone
  /// reads for a second, and anything quick enough to notice would be a
  /// distraction rather than a backdrop.
  final Duration period;

  @override
  State<MandalaBackdrop> createState() => _MandalaBackdropState();
}

class _MandalaBackdropState extends State<MandalaBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Honour the system's "remove animations" setting. Someone who has
    // turned that on does not want decoration moving on its own, and for
    // some people motion like this is not merely unwanted.
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _controller.isAnimating) {
      _controller.stop();
    } else if (!still && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Sized to the height available, so the entire ring is visible
          // and nothing is clipped as it turns.
          final usable = constraints.maxHeight - widget.topInset;
          final side = usable * widget.heightFraction;
          if (side <= 0) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned(
                left: constraints.maxWidth - side - widget.rightInset,
                top: widget.topInset + (usable - side) / 2,
                width: side,
                height: side,
                child: RotationTransition(
                  turns: _controller,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MandalaPainter(
                        widget.color,
                        widget.petals,
                        widget.showInnerCircle,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MandalaPainter extends CustomPainter {
  _MandalaPainter(this.color, this.petals, this.showInnerCircle);

  final Color color;
  final int petals;
  final bool showInnerCircle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Centred in its own square: the widget above it decides where that
    // square sits, and rotation then turns the pattern about its own axis.
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color;

    // 0.52 is the ring the petals spring from, so it is the edge of the
    // mandala's clear centre; 0.30 is the small circle inside that.
    final rings = showInnerCircle
        ? [radius * 0.30, radius * 0.52, radius * 0.78]
        : [radius * 0.52, radius * 0.78];
    for (final r in rings) {
      canvas.drawCircle(center, r, stroke);
    }

    // Petals: a ring of arcs, each rotated one step further round.
    final petalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = color;
    for (var i = 0; i < petals; i++) {
      final angle = (2 * math.pi / petals) * i;
      final inner = radius * 0.52;
      final outer = radius * 0.78;
      final spread = math.pi / petals;
      final path = Path()
        ..moveTo(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        )
        ..quadraticBezierTo(
          center.dx + outer * math.cos(angle - spread),
          center.dy + outer * math.sin(angle - spread),
          center.dx + outer * math.cos(angle),
          center.dy + outer * math.sin(angle),
        )
        ..quadraticBezierTo(
          center.dx + outer * math.cos(angle + spread),
          center.dy + outer * math.sin(angle + spread),
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        );
      canvas.drawPath(path, petalPaint);
    }
  }

  @override
  bool shouldRepaint(_MandalaPainter old) =>
      old.color != color ||
      old.petals != petals ||
      old.showInnerCircle != showInnerCircle;
}
