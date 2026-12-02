/// Gasto del negocio (no mercancía: el costo de lo vendido sale de cada
/// venta). Montos en centavos.
enum CategoriaGasto {
  arriendo('Arriendo'),
  servicios('Servicios (luz, agua, gas, internet)'),
  nomina('Nómina y ayudantes'),
  transporte('Transporte y domicilios'),
  impuestos('Impuestos y trámites'),
  otros('Otros');

  const CategoriaGasto(this.label);
  final String label;

  /// Sin la aclaración entre paréntesis (listas y chips).
  String get corto => label.split(' (').first;

  static CategoriaGasto desde(String? nombre) => CategoriaGasto.values
      .firstWhere((c) => c.name == nombre, orElse: () => CategoriaGasto.otros);
}

class Gasto {
  const Gasto({
    required this.id,
    required this.storeId,
    required this.categoria,
    required this.monto,
    required this.fecha,
    this.nota,
  });

  final int id;
  final int storeId;
  final CategoriaGasto categoria;

  /// Centavos, > 0.
  final int monto;
  final DateTime fecha;
  final String? nota;

  Map<String, Object?> toMap() => {
    'storeId': storeId,
    'categoria': categoria.name,
    'monto': monto,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
  };

  static Gasto fromMap(int id, Map<String, Object?> m) => Gasto(
    id: id,
    storeId: m['storeId'] as int,
    categoria: CategoriaGasto.desde(m['categoria'] as String?),
    monto: m['monto'] as int,
    fecha: DateTime.parse(m['fecha'] as String),
    nota: m['nota'] as String?,
  );
}

abstract interface class GastosRepository {
  /// Lanza [ArgumentError] si el monto no es > 0 o falta la sucursal.
  Future<Gasto> agregar(Gasto gasto);
  Future<void> eliminar(int id);

  /// Gastos de la sucursal con fecha en `[desde, hasta)`, más recientes primero.
  Future<List<Gasto>> enRango({
    required int storeId,
    required DateTime desde,
    required DateTime hasta,
  });
}
