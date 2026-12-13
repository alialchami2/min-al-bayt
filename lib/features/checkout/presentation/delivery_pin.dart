import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../design/app_design.dart';

class DeliveryPin extends StatelessWidget {
  const DeliveryPin({super.key});

  static const _size = Size(26, 34);

  static Future<BitmapDescriptor> bitmap() async {
    const scale = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    const _PinPainter().paint(canvas, _size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (_size.width * scale).round(),
        (_size.height * scale).round(),
      );
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        return BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          width: _size.width,
          height: _size.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: _size, painter: _PinPainter());
}

class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final pin = Path()
      ..moveTo(size.width / 2, size.height)
      ..cubicTo(10, 30, 0, 20, 0, 13)
      ..arcToPoint(const Offset(26, 13), radius: const Radius.circular(13))
      ..cubicTo(26, 20, 16, 30, 13, 34)
      ..close();
    canvas.drawPath(pin, Paint()..color = AppDesign.brand);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => false;
}
