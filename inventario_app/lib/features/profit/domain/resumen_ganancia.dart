import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

/// Lo que dejó un producto en el periodo.
class MargenProducto {
  const MargenProducto({
    required this.productId,
    required this.nombre,
    required this.unidades,
    required this.ingresos,
    required this.costo,
    required this.sinCosto,
  });

  final int productId;
  final String nombre;
  final int unidades;
  final int ingresos;
  final int costo;

  /// No tiene costo registrado: su ganancia no es confiable.
  final bool sinCosto;

  int get ganancia => ingresos - costo;

  /// 0–1; 0 si no hubo ingresos.
  double get margen => ingresos > 0 ? ganancia / ingresos : 0;
}

/// Ganancia real de un periodo: ventas − costo de lo vendido − gastos.
/// Todo en centavos.
class ResumenGanancia {
  const ResumenGanancia({
    required this.ventas,
    required this.numeroVentas,
    required this.costoVendido,
    required this.gastos,
    required this.gastosPorCategoria,
    required this.productos,
    required this.lineasSinCosto,
  });

  final int ventas;
  final int numeroVentas;
  final int costoVendido;
  final int gastos;
  final Map<CategoriaGasto, int> gastosPorCategoria;

  /// Ordenados de más a menos ganancia.
  final List<MargenProducto> productos;

  /// Líneas vendidas sin costo conocido (ni al vender ni hoy).
  final int lineasSinCosto;

  int get utilidadBruta => ventas - costoVendido;
  int get gananciaReal => utilidadBruta - gastos;
  double get margenBruto => ventas > 0 ? utilidadBruta / ventas : 0;

  /// [costoActual]: costo de hoy por producto, para ventas viejas que no
  /// guardaron el costo al vender.
  static ResumenGanancia calcular({
    required List<SaleEntity> ventas,
    required List<Gasto> gastos,
    required Map<int, int> costoActual,
  }) {
    var total = 0;
    var costoTotal = 0;
    var sinCosto = 0;
    final porProducto = <int, _Acumulado>{};
    for (final v in ventas) {
      total += v.totalAmount;
      for (final i in v.items) {
        final unit = i.unitCost ?? costoActual[i.productId];
        final conocido = unit != null && unit > 0;
        if (!conocido) sinCosto++;
        final costo = (unit ?? 0) * i.quantity;
        costoTotal += costo;
        final a = porProducto.putIfAbsent(
          i.productId,
          () => _Acumulado(i.productName),
        );
        a.unidades += i.quantity;
        a.ingresos += i.totalPrice;
        a.costo += costo;
        a.sinCosto = a.sinCosto || !conocido;
      }
    }
    final porCategoria = <CategoriaGasto, int>{};
    var totalGastos = 0;
    for (final g in gastos) {
      totalGastos += g.monto;
      porCategoria[g.categoria] = (porCategoria[g.categoria] ?? 0) + g.monto;
    }
    final productos = [
      for (final MapEntry(key: id, value: a) in porProducto.entries)
        MargenProducto(
          productId: id,
          nombre: a.nombre,
          unidades: a.unidades,
          ingresos: a.ingresos,
          costo: a.costo,
          sinCosto: a.sinCosto,
        ),
    ]..sort((a, b) => b.ganancia.compareTo(a.ganancia));
    return ResumenGanancia(
      ventas: total,
      numeroVentas: ventas.length,
      costoVendido: costoTotal,
      gastos: totalGastos,
      gastosPorCategoria: porCategoria,
      productos: productos,
      lineasSinCosto: sinCosto,
    );
  }
}

class _Acumulado {
  _Acumulado(this.nombre);
  final String nombre;
  int unidades = 0;
  int ingresos = 0;
  int costo = 0;
  bool sinCosto = false;
}

/// Primer día del mes de [d] y del siguiente: rango `[desde, hasta)`.
({DateTime from, DateTime to}) rangoDelMes(DateTime d) =>
    (from: DateTime(d.year, d.month), to: DateTime(d.year, d.month + 1));
