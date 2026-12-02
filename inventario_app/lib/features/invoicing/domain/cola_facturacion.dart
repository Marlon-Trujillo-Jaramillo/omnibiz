import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_ports.dart';

/// Resultado de un intento de vaciar la cola.
class ResumenEnvio {
  const ResumenEnvio({
    this.aceptados = 0,
    this.rechazados = 0,
    this.pendientes = 0,
    this.sinConexion = false,
  });

  final int aceptados;
  final int rechazados;
  final int pendientes;
  final bool sinConexion;
}

/// Cola de documentos POS: se emiten al vender (con o sin internet) y se
/// transmiten en orden cuando hay conexión, siempre con el mismo número.
///
/// Rendimiento: emitir es una escritura local (no espera a la red), así que
/// la venta no se demora; transmitir corre aparte y se detiene al primer
/// "sin conexión" (no gasta batería probando el resto).
class ColaFacturacion {
  ColaFacturacion({
    required InvoicingRepository repository,
    required TransmisorPos transmisor,
    DateTime Function()? reloj,
  }) : _repo = repository,
       _transmisor = transmisor,
       _reloj = reloj ?? DateTime.now;

  final InvoicingRepository _repo;
  final TransmisorPos _transmisor;
  final DateTime Function() _reloj;
  bool _enviando = false;

  /// Reserva el documento de una venta recién hecha. Null si la sucursal no
  /// factura electrónicamente.
  Future<PosDocument?> emitirParaVenta({
    required int storeId,
    required int saleId,
    required int total,
  }) => _repo.reservarDocumento(
    storeId: storeId,
    saleId: saleId,
    total: total,
    ahora: _reloj(),
  );

  Future<ResumenEnvio> enviarPendientes({required int storeId}) async {
    if (_enviando) return const ResumenEnvio();
    _enviando = true;
    try {
      final settings = await _repo.settings(storeId: storeId);
      final pendientes = await _repo.pendientes(storeId: storeId);
      if (settings == null || pendientes.isEmpty) {
        return ResumenEnvio(pendientes: pendientes.length);
      }
      var aceptados = 0, rechazados = 0;
      for (var i = 0; i < pendientes.length; i++) {
        final doc = pendientes[i];
        final ahora = _reloj();
        final resultado = await _transmisor.transmitir(doc, settings);
        switch (resultado) {
          case Aceptado(:final cude):
            await _repo.registrarConexion(ahora);
            await _repo.actualizar(
              doc.copyWith(
                estado: EstadoDocumento.aceptado,
                cude: cude,
                intentos: doc.intentos + 1,
                ultimoIntento: ahora,
              ),
            );
            aceptados++;
          case Rechazado(:final motivo):
            await _repo.registrarConexion(ahora);
            await _repo.actualizar(
              doc.copyWith(
                estado: EstadoDocumento.rechazado,
                motivo: motivo,
                intentos: doc.intentos + 1,
                ultimoIntento: ahora,
              ),
            );
            rechazados++;
          case SinConexion():
            await _repo.registrarSinConexion(ahora);
            await _repo.actualizar(
              doc.copyWith(intentos: doc.intentos + 1, ultimoIntento: ahora),
            );
            return ResumenEnvio(
              aceptados: aceptados,
              rechazados: rechazados,
              pendientes: pendientes.length - i,
              sinConexion: true,
            );
        }
      }
      return ResumenEnvio(aceptados: aceptados, rechazados: rechazados);
    } finally {
      _enviando = false;
    }
  }
}
