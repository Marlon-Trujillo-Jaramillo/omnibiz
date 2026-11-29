import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/shared/providers/breb_qr_provider.dart';

Future<Uint8List> _pngOf(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF000000),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<Size> _sizeOf(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  return Size(frame.image.width.toDouble(), frame.image.height.toDouble());
}

void main() {
  testWidgets('reduce una imagen grande conservando la proporción', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final out = await BrebQrImage.normalize(await _pngOf(1440, 960));
      expect(await _sizeOf(out), const Size(720, 480));
    });
  });

  testWidgets('deja igual una imagen pequeña', (tester) async {
    await tester.runAsync(() async {
      final out = await BrebQrImage.normalize(await _pngOf(300, 300));
      expect(await _sizeOf(out), const Size(300, 300));
    });
  });

  testWidgets('rechaza lo que no es una imagen', (tester) async {
    await tester.runAsync(() async {
      await expectLater(
        BrebQrImage.normalize(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<BrebQrImageException>()),
      );
      await expectLater(
        BrebQrImage.normalize(Uint8List(0)),
        throwsA(isA<BrebQrImageException>()),
      );
    });
  });
}
