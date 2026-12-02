import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_ports.dart';

/// Transmisor de prueba: acepta cada documento con un CUDE de forma real
/// (SHA-384 en hexadecimal) y NO envía nada a la DIAN. [sinConexion] simula
/// que no hay internet, para ver la cola y los avisos de contingencia.
class TransmisorSimulado implements TransmisorPos {
  TransmisorSimulado({this.sinConexion = false});

  bool sinConexion;

  @override
  String get nombre => 'simulado';

  @override
  bool get simulado => true;

  @override
  Future<ResultadoTransmision> transmitir(
    PosDocument documento,
    FiscalSettings settings,
  ) async {
    if (sinConexion) return const SinConexion();
    final semilla = [
      documento.numeroCompleto,
      documento.creadoEn.toIso8601String(),
      documento.total,
      settings.nit,
    ].join('|');
    return Aceptado(sha384.convert(utf8.encode(semilla)).toString());
  }
}
