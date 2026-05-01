import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/colors.dart';

class MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint bg = Paint()..color = const Color(0xFF1B334B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      bg,
    );

    final Paint grid = Paint()
      ..color = const Color(0xFF9FC8E8).withValues(alpha: 0.18)
      ..strokeWidth = 1;

    const int cols = 8;
    const int rows = 5;
    for (int i = 1; i < cols; i++) {
      final double x = size.width * i / cols;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (int i = 1; i < rows; i++) {
      final double y = size.height * i / rows;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final Paint road = Paint()
      ..color = Colors.white.withValues(alpha: 0.48)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;

    canvas.drawLine(Offset(size.width * 0.08, size.height * 0.30),
        Offset(size.width * 0.92, size.height * 0.30), road);
    canvas.drawLine(Offset(size.width * 0.10, size.height * 0.66),
        Offset(size.width * 0.90, size.height * 0.66), road);
    canvas.drawLine(Offset(size.width * 0.35, size.height * 0.08),
        Offset(size.width * 0.35, size.height * 0.92), road);
    canvas.drawLine(Offset(size.width * 0.70, size.height * 0.10),
        Offset(size.width * 0.70, size.height * 0.90), road);

    final Paint river = Paint()..color = blue.withValues(alpha: 0.32);

    final Path riverOne = Path()
      ..moveTo(size.width * 0.02, size.height * 0.12)
      ..quadraticBezierTo(size.width * 0.20, size.height * 0.20, size.width * 0.34, size.height * 0.10)
      ..quadraticBezierTo(size.width * 0.48, size.height * 0.02, size.width * 0.55, size.height * 0.12)
      ..quadraticBezierTo(size.width * 0.44, size.height * 0.20, size.width * 0.30, size.height * 0.22)
      ..quadraticBezierTo(size.width * 0.15, size.height * 0.24, size.width * 0.02, size.height * 0.12)
      ..close();

    final Path riverTwo = Path()
      ..moveTo(size.width * 0.46, size.height * 0.70)
      ..quadraticBezierTo(size.width * 0.58, size.height * 0.60, size.width * 0.72, size.height * 0.70)
      ..quadraticBezierTo(size.width * 0.88, size.height * 0.80, size.width * 0.94, size.height * 0.92)
      ..quadraticBezierTo(size.width * 0.78, size.height * 0.92, size.width * 0.64, size.height * 0.84)
      ..quadraticBezierTo(size.width * 0.52, size.height * 0.78, size.width * 0.46, size.height * 0.70)
      ..close();

    canvas.drawPath(riverOne, river);
    canvas.drawPath(riverTwo, river);

    _drawPin(
      canvas,
      size,
      dx: size.width * 0.32,
      dy: size.height * 0.48,
      color: red,
      label: 'Taal',
    );
    _drawPin(
      canvas,
      size,
      dx: size.width * 0.55,
      dy: size.height * 0.55,
      color: red,
      label: 'Lipa',
    );
    _drawPin(
      canvas,
      size,
      dx: size.width * 0.70,
      dy: size.height * 0.38,
      color: amber,
      label: 'Sto. Tomas',
    );
    _drawPin(
      canvas,
      size,
      dx: size.width * 0.20,
      dy: size.height * 0.68,
      color: amber,
      label: 'Ibaan',
    );
    _drawPin(
      canvas,
      size,
      dx: size.width * 0.80,
      dy: size.height * 0.62,
      color: green,
      label: 'Resolved',
    );
  }

  void _drawPin(
    Canvas canvas,
    Size size, {
    required double dx,
    required double dy,
    required Color color,
    required String label,
  }) {
    final Paint pin = Paint()..color = color;
    final Paint border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;

    canvas.drawCircle(Offset(dx, dy), 7, pin);
    canvas.drawCircle(Offset(dx, dy), 7, border);

    final TextPainter labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.min(size.width * 0.45, 90));

    const double horizontalPadding = 6;
    const double verticalPadding = 3;
    final Rect bubbleRect = Rect.fromLTWH(
      dx - (labelPainter.width / 2) - horizontalPadding,
      dy + 10,
      labelPainter.width + (horizontalPadding * 2),
      labelPainter.height + (verticalPadding * 2),
    );

    final RRect bubble = RRect.fromRectAndRadius(bubbleRect, const Radius.circular(6));
    canvas.drawRRect(bubble, Paint()..color = const Color(0xFF0F2640).withValues(alpha: 0.95));
    labelPainter.paint(
      canvas,
      Offset(
        bubbleRect.left + horizontalPadding,
        bubbleRect.top + verticalPadding,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
