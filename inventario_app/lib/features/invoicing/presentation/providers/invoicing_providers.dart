import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/features/invoicing/data/sembast_invoicing_repository.dart';
import 'package:inventario_app/features/invoicing/data/transmisor_simulado.dart';
import 'package:inventario_app/features/invoicing/domain/cola_facturacion.dart';
import 'package:inventario_app/features/invoicing/domain/contingencia.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_ports.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';

final invoicingRepositoryProvider = Provider<InvoicingRepository>(
  (ref) => SembastInvoicingRepository(ref.watch(databaseProvider)),
);

/// Demo: simula que no hay internet para ver la cola y los avisos.
final simularSinConexionProvider = StateProvider<bool>((ref) => false);

/// Hoy simulado (OmniBiz no pide permiso de internet). El real va en el
/// complemento de facturación.
final transmisorPosProvider = Provider<TransmisorSimulado>(
  (ref) =>
      TransmisorSimulado(sinConexion: ref.watch(simularSinConexionProvider)),
);

final colaFacturacionProvider = Provider<ColaFacturacion>(
  (ref) => ColaFacturacion(
    repository: ref.watch(invoicingRepositoryProvider),
    transmisor: ref.watch(transmisorPosProvider),
  ),
);

/// Datos fiscales de la sucursal actual; null = no factura electrónicamente.
final fiscalSettingsProvider = FutureProvider.autoDispose<FiscalSettings?>((
  ref,
) {
  final storeId = ref.watch(currentStoreProvider);
  if (storeId == null) return Future.value();
  return ref.watch(invoicingRepositoryProvider).settings(storeId: storeId);
});

/// Pendientes y nivel de urgencia (avisos a las 24 y 40 h del límite de 48 h).
final contingenciaProvider = FutureProvider.autoDispose<EstadoContingencia>((
  ref,
) async {
  final storeId = ref.watch(currentStoreProvider);
  final repo = ref.watch(invoicingRepositoryProvider);
  if (storeId == null) {
    return const EstadoContingencia(
      nivel: NivelContingencia.alDia,
      pendientes: 0,
    );
  }
  return Contingencia.evaluar(
    pendientes: await repo.pendientes(storeId: storeId),
    caidas: await repo.caidas(),
    ahora: DateTime.now(),
  );
});

final documentosRecientesProvider =
    FutureProvider.autoDispose<List<PosDocument>>((ref) {
      final storeId = ref.watch(currentStoreProvider);
      if (storeId == null) return Future.value(const []);
      return ref
          .watch(invoicingRepositoryProvider)
          .recientes(storeId: storeId, limite: 10);
    });

/// Emite el documento POS de una venta y trata de enviar la cola. Corre en
/// segundo plano: la venta ya está guardada y el cajero no espera a la red.
Future<void> facturarVentaEnSegundoPlano(
  WidgetRef ref, {
  required int storeId,
  required int saleId,
  required int total,
}) async {
  final cola = ref.read(colaFacturacionProvider);
  try {
    final doc = await cola.emitirParaVenta(
      storeId: storeId,
      saleId: saleId,
      total: total,
    );
    if (doc == null) return;
    await cola.enviarPendientes(storeId: storeId);
  } catch (_) {
    // Queda en la cola; se reintenta desde Ajustes o con la próxima venta.
  } finally {
    ref
      ..invalidate(contingenciaProvider)
      ..invalidate(documentosRecientesProvider)
      ..invalidate(fiscalSettingsProvider);
  }
}
