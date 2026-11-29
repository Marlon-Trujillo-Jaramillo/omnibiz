import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Si después de cada venta se abre el recibo para imprimir o compartir.
///
/// Por defecto no: abrir la hoja del sistema en cada venta interrumpe al
/// cajero y tapa la celebración. El recibo siempre se guarda, y se puede
/// imprimir o compartir después desde el historial.
final receiptAfterSaleProvider =
    NotifierProvider<ReceiptAfterSaleNotifier, bool>(
      ReceiptAfterSaleNotifier.new,
    );

class ReceiptAfterSaleNotifier extends Notifier<bool> {
  static const _key = 'omni_receipt_after_sale';
  static const _storage = FlutterSecureStorage();

  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final value = await _storage.read(key: _key);
      if (value == 'true') state = true;
    } catch (_) {
      // Sin preferencia guardada: no se abre.
    }
  }

  Future<void> set(bool value) async {
    state = value;
    await _storage.write(key: _key, value: '$value');
  }
}
