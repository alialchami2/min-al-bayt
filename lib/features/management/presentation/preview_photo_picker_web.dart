import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

Future<String?> pickPreviewPhoto({required int maxSide}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  input.style.display = 'none';
  final selected = Completer<web.File?>();
  input.addEventListener(
    'change',
    ((web.Event _) {
      if (!selected.isCompleted) selected.complete(input.files?.item(0));
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!selected.isCompleted) selected.complete(null);
    }).toJS,
  );
  web.document.body?.append(input);
  try {
    input.click();
    final file = await selected.future;
    if (file == null) return null;
    if (!const ['image/jpeg', 'image/png', 'image/webp'].contains(file.type) ||
        file.size > 20 * 1024 * 1024) {
      throw const FormatException('Unsupported image file');
    }
    final url = web.URL.createObjectURL(file);
    try {
      final image = web.HTMLImageElement()..src = url;
      await image.decode().toDart;
      final scale = math.min(
        1.0,
        maxSide / math.max(image.naturalWidth, image.naturalHeight),
      );
      final canvas = web.HTMLCanvasElement()
        ..width = math.max(1, (image.naturalWidth * scale).round())
        ..height = math.max(1, (image.naturalHeight * scale).round());
      final context = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      context.fillStyle = '#ffffff'.toJS;
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.drawImage(image, 0, 0, canvas.width, canvas.height);
      return canvas.toDataURL('image/jpeg', .80.toJS);
    } finally {
      web.URL.revokeObjectURL(url);
    }
  } finally {
    input.remove();
  }
}
