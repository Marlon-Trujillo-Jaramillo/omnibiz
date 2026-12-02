import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:sembast/sembast.dart';

class SembastGastosRepository implements GastosRepository {
  SembastGastosRepository(this._db);

  final Database _db;
  static final _store = intMapStoreFactory.store('expenses');

  @override
  Future<Gasto> agregar(Gasto gasto) async {
    if (gasto.monto <= 0) {
      throw ArgumentError.value(gasto.monto, 'monto', 'debe ser mayor a cero');
    }
    if (gasto.storeId <= 0) {
      throw ArgumentError.value(gasto.storeId, 'storeId', 'sin sucursal');
    }
    final id = await _store.add(_db, gasto.toMap());
    return Gasto.fromMap(id, gasto.toMap());
  }

  @override
  Future<void> eliminar(int id) => _store.record(id).delete(_db);

  @override
  Future<List<Gasto>> enRango({
    required int storeId,
    required DateTime desde,
    required DateTime hasta,
  }) async {
    // Fechas ISO-8601 locales: el orden de texto es el orden cronológico.
    final snaps = await _store.find(
      _db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('storeId', storeId),
          Filter.greaterThanOrEquals('fecha', desde.toIso8601String()),
          Filter.lessThan('fecha', hasta.toIso8601String()),
        ]),
        sortOrders: [SortOrder('fecha', false)],
      ),
    );
    return [for (final s in snaps) Gasto.fromMap(s.key, s.value)];
  }
}
