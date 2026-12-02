import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';

abstract interface class InvoicingRepository {
  Future<FiscalSettings?> settings({required int storeId});

  /// Guarda los datos. Si ya había datos con el mismo prefijo, conserva el
  /// consecutivo (editar el NIT no reinicia la numeración).
  Future<FiscalSettings> saveSettings(FiscalSettings settings);

  Future<void> disable({required int storeId});

  /// Reserva el siguiente número y crea el documento PENDIENTE de la venta en
  /// UNA transacción: dos ventas nunca reciben el mismo número. Si la venta ya
  /// tiene documento lo devuelve (idempotente). Null si la facturación no está
  /// activa o se acabó el rango.
  Future<PosDocument?> reservarDocumento({
    required int storeId,
    required int saleId,
    required int total,
    required DateTime ahora,
  });

  /// Pendientes de transmitir, en orden de número.
  Future<List<PosDocument>> pendientes({required int storeId});

  /// Los más recientes primero.
  Future<List<PosDocument>> recientes({required int storeId, int limite = 20});

  Future<void> actualizar(PosDocument documento);

  Future<List<Outage>> caidas();

  /// Abre una caída si no hay una abierta.
  Future<void> registrarSinConexion(DateTime ahora);

  /// Cierra la caída abierta, si hay.
  Future<void> registrarConexion(DateTime ahora);
}

sealed class ResultadoTransmision {
  const ResultadoTransmision();
}

class Aceptado extends ResultadoTransmision {
  const Aceptado(this.cude);
  final String cude;
}

class Rechazado extends ResultadoTransmision {
  const Rechazado(this.motivo);
  final String motivo;
}

/// No hubo conexión (o el proveedor no respondió): se reintenta luego con el
/// mismo número.
class SinConexion extends ResultadoTransmision {
  const SinConexion();
}

/// Quien transmite a la DIAN. OmniBiz no pide permiso de internet: la versión
/// actual usa un transmisor simulado (modo de prueba); el real va en el
/// complemento de facturación, que sí lo pide.
abstract interface class TransmisorPos {
  String get nombre;
  bool get simulado;

  Future<ResultadoTransmision> transmitir(
    PosDocument documento,
    FiscalSettings settings,
  );
}
