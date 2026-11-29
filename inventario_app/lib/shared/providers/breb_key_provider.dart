import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tipos de llave de Bre-B (pagos inmediatos del Banco de la República).
enum BrebKeyType {
  phone('Celular'),
  email('Correo'),
  document('Documento'),
  alphanumeric('Alfanumérica');

  const BrebKeyType(this.label);
  final String label;
}

/// Validación local de la llave con la que el negocio recibe pagos Bre-B.
///
/// La app no mueve dinero: muestra la llave y el monto para que el cliente
/// transfiera desde su banco, y el cajero confirma la venta al ver el pago.
abstract final class BrebKey {
  static final _phone = RegExp(r'^3\d{9}$');
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _document = RegExp(r'^\d{5,12}$');
  static final _alphanumeric = RegExp(r'^@[A-Za-z0-9._-]{3,20}$');

  /// Quita espacios y, en celulares/documentos, separadores.
  static String clean(String raw) {
    final t = raw.trim();
    if (t.startsWith('@') || t.contains('@')) return t;
    return t.replaceAll(RegExp(r'[\s.-]'), '');
  }

  static BrebKeyType? typeOf(String raw) {
    final v = clean(raw);
    if (_alphanumeric.hasMatch(v)) return BrebKeyType.alphanumeric;
    if (_email.hasMatch(v)) return BrebKeyType.email;
    if (_phone.hasMatch(v)) return BrebKeyType.phone;
    if (_document.hasMatch(v)) return BrebKeyType.document;
    return null;
  }

  /// Mensaje de error para el formulario, o `null` si la llave es válida.
  static String? validate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Escribe tu llave Bre-B';
    if (typeOf(raw) == null) {
      return 'Usa tu celular, correo, número de documento o una llave que '
          'empiece por @';
    }
    return null;
  }
}

final brebKeyProvider = NotifierProvider<BrebKeyNotifier, String?>(
  BrebKeyNotifier.new,
);

/// Llave Bre-B del negocio (en almacenamiento seguro). `null` = sin configurar.
class BrebKeyNotifier extends Notifier<String?> {
  static const storageKey = 'breb_key';
  static const _storage = FlutterSecureStorage();

  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final value = await _storage.read(key: storageKey);
      if (value != null && value.isNotEmpty) state = value;
    } catch (_) {
      // Sin llave guardada: el cobro con Bre-B pedirá configurarla.
    }
  }

  /// Guarda la llave ya validada; `null` o vacío la borra.
  Future<void> set(String? value) async {
    final cleaned = value == null ? null : BrebKey.clean(value);
    if (cleaned == null || cleaned.isEmpty) {
      state = null;
      await _storage.delete(key: storageKey);
      return;
    }
    state = cleaned;
    await _storage.write(key: storageKey, value: cleaned);
  }
}
