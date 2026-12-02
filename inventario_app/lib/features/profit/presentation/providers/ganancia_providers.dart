import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/profit/data/sembast_gastos_repository.dart';
import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:inventario_app/features/profit/domain/resumen_ganancia.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';

final gastosRepositoryProvider = Provider<GastosRepository>(
  (ref) => SembastGastosRepository(ref.watch(databaseProvider)),
);

/// Primer día del mes que se está mirando.
final mesGananciaProvider = StateProvider.autoDispose<DateTime>((ref) {
  final hoy = DateTime.now();
  return DateTime(hoy.year, hoy.month);
});

final gastosDelMesProvider = FutureProvider.autoDispose<List<Gasto>>((ref) {
  final storeId = ref.watch(currentStoreProvider);
  if (storeId == null) return const [];
  final r = rangoDelMes(ref.watch(mesGananciaProvider));
  return ref
      .watch(gastosRepositoryProvider)
      .enRango(storeId: storeId, desde: r.from, hasta: r.to);
});

final resumenGananciaProvider = FutureProvider.autoDispose<ResumenGanancia>((
  ref,
) async {
  final rango = rangoDelMes(ref.watch(mesGananciaProvider));
  final ventas = await ref.watch(salesInRangeProvider(rango).future);
  final gastos = await ref.watch(gastosDelMesProvider.future);
  final productos = await ref.watch(productsProvider.future);
  return ResumenGanancia.calcular(
    ventas: ventas,
    gastos: gastos,
    costoActual: {for (final p in productos) p.id: p.costPrice},
  );
});
