import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// La imagen no se pudo usar como código QR.
class BrebQrImageException implements Exception {
  const BrebQrImageException(this.message);
  final String message;

  @override
  String toString() => 'BrebQrImageException: $message';
}

/// Prepara la imagen del QR que da el banco para guardarla.
abstract final class BrebQrImage {
  /// Tamaño máximo del archivo que elige el usuario (una foto de celular).
  static const maxInputBytes = 8 * 1024 * 1024;

  /// Lado mayor con el que se guarda: nítido en pantalla y en el PDF sin
  /// pesar en el almacenamiento seguro.
  static const maxSide = 720;

  /// Decodifica [bytes], reduce la imagen si es más grande que [maxSide] y la
  /// devuelve como PNG. Lanza [BrebQrImageException] si no es una imagen.
  static Future<Uint8List> normalize(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const BrebQrImageException('El archivo está vacío.');
    }
    if (bytes.length > maxInputBytes) {
      throw const BrebQrImageException(
        'La imagen pesa más de 8 MB. Usa una captura del QR.',
      );
    }
    final ui.Codec codec;
    final ui.FrameInfo frame;
    try {
      // `instantiateImageCodecWithSize` funciona también en web (allí
      // `ImageDescriptor.encoded` no está implementado).
      codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(bytes),
        getTargetSize: (width, height) {
          final longest = width > height ? width : height;
          if (longest <= maxSide) return ui.TargetImageSize(width: width);
          final scale = maxSide / longest;
          return ui.TargetImageSize(
            width: (width * scale).round(),
            height: (height * scale).round(),
          );
        },
      );
      frame = await codec.getNextFrame();
    } catch (_) {
      throw const BrebQrImageException(
        'No es una imagen válida. Usa la imagen PNG o JPG que da tu banco.',
      );
    }
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) {
      throw const BrebQrImageException('No se pudo procesar la imagen.');
    }
    return data.buffer.asUint8List();
  }
}

final brebQrProvider = NotifierProvider<BrebQrNotifier, Uint8List?>(
  BrebQrNotifier.new,
);

/// Imagen PNG del código QR de cobro que el banco le da al negocio (en
/// almacenamiento seguro, junto a la llave). `null` = sin configurar.
class BrebQrNotifier extends Notifier<Uint8List?> {
  static const _key = 'breb_qr_png';
  static const _storage = FlutterSecureStorage();

  @override
  Uint8List? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final value = await _storage.read(key: _key);
      if (value != null && value.isNotEmpty) state = base64Decode(value);
    } catch (_) {
      // Sin QR guardado: el cobro con Bre-B muestra solo la llave.
    }
  }

  /// Guarda la imagen ya normalizada con [BrebQrImage.normalize].
  Future<void> set(Uint8List png) async {
    state = png;
    await _storage.write(key: _key, value: base64Encode(png));
  }

  Future<void> clear() async {
    state = null;
    await _storage.delete(key: _key);
  }
}
