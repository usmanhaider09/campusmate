import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The CampusMate "CM" monogram: an open ring (the C) with an M inside it.
///
/// It is drawn in code, so it stays sharp at any size and is exactly the
/// same shape as the launcher icon. Geometry is in a 1024 x 1024 box.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    required this.size,
    required this.ring,
    required this.letter,
    this.zoom = 1.0,
  });

  final double size;

  /// Colour of the C.
  final Color ring;

  /// Colour of the M.
  final Color letter;

  /// 1.0 draws the mark as in the launcher icon; larger fills a tile more.
  final double zoom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkPainter(ring: ring, letter: letter, zoom: zoom),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.ring, required this.letter, required this.zoom});

  final Color ring;
  final Color letter;
  final double zoom;

  static const _cx = 546.0;
  static const _cy = 512.0;
  static const _ringRadius = 318.0;
  static const _ringWidth = 92.0;
  static const _gapDegrees = 42.0; // half of the opening, which faces right
  static const _mLeft = 400.0;
  static const _mRight = 692.0;
  static const _mTop = 368.0;
  static const _mBottom = 656.0;
  static const _mWidth = 68.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Scale the 1024 box to the widget, then zoom around the centre.
    final k = size.width / 1024.0;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k * zoom);
    canvas.translate(-512, -512);

    final ringPaint = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ringWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final gap = _gapDegrees * math.pi / 180;
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(_cx, _cy), radius: _ringRadius),
      gap,
      2 * math.pi - 2 * gap,
      false,
      ringPaint,
    );

    const mid = (_mLeft + _mRight) / 2;
    final path = Path()
      ..moveTo(_mLeft, _mBottom)
      ..lineTo(_mLeft, _mTop)
      ..lineTo(mid, _mBottom - (_mBottom - _mTop) * 0.30)
      ..lineTo(_mRight, _mTop)
      ..lineTo(_mRight, _mBottom);
    final letterPaint = Paint()
      ..color = letter
      ..style = PaintingStyle.stroke
      ..strokeWidth = _mWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(path, letterPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.ring != ring || old.letter != letter || old.zoom != zoom;
}
