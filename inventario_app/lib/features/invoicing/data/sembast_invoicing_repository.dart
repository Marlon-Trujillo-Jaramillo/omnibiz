import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_ports.dart';
import 'package:sembast/sembast.dart';

/// Tres stores (cifrados como el resto de la base):
/// - `fiscal_settings`: una fila por sucursal, con clave = storeId.
/// - `pos_documents`: un documento por venta (storeId + saleId únicos).
/// - `connectivity_outages`: caídas de conexión (evidencia de contingencia).
class SembastInvoicingRepository implements InvoicingRepository {
  SembastInvoicingRepository(this._db);

  final Database _db;
  static final _settings = intMapStoreFactory.store('fiscal_settings');
  static final _docs = intMapStoreFactory.store('pos_documents');
  static final _caidas = intMapStoreFactory.store('connectivity_outages');

  @override
  Future<FiscalSettings?> settings({required int storeId}) async {
    final map = await _settings.record(storeId).get(_db);
    return map == null ? null : _settingsFromMap(storeId, map);
  }

  @override
  Future<FiscalSettings> saveSettings(FiscalSettings s) async {
    return _db.transaction((txn) async {
      final anterior = await _settings.record(s.storeId).get(txn);
      var siguiente = s.rangoDesde;
      if (anterior != null &&
          anterior['prefijo'] == s.prefijo &&
          (anterior['siguienteNumero'] as int) >= s.rangoDesde) {
        siguiente = anterior['siguienteNumero'] as int;
      }
      final guardado = FiscalSettings(
        storeId: s.storeId,
        motivo: s.motivo,
        nit: s.nit,
        razonSocial: s.razonSocial,
        resolucion: s.resolucion,
        prefijo: s.prefijo,
        rangoDesde: s.rangoDesde,
        rangoHasta: s.rangoHasta,
        siguienteNumero: siguiente,
        activadaEn: anterior == null
            ? s.activadaEn
            : DateTime.fromMillisecondsSinceEpoch(
                anterior['activadaEn'] as int,
              ),
      );
      await _settings.record(s.storeId).put(txn, _settingsToMap(guardado));
      return guardado;
    });
  }

  @override
  Future<void> disable({required int storeId}) =>
      _settings.record(storeId).delete(_db);

  @override
  Future<PosDocument?> reservarDocumento({
    required int storeId,
    required int saleId,
    required int total,
    required DateTime ahora,
  }) {
    return _db.transaction((txn) async {
      final map = await _settings.record(storeId).get(txn);
      if (map == null) return null;
      final existente = await _docs.findFirst(
        txn,
        finder: Finder(
          filter: Filter.and([
            Filter.equals('storeId', storeId),
            Filter.equals('saleId', saleId),
          ]),
        ),
      );
      if (existente != null) {
        return _docFromMap(existente.key, existente.value);
      }
      final s = _settingsFromMap(storeId, map);
      if (s.siguienteNumero > s.rangoHasta) return null;
      final doc = {
        'storeId': storeId,
        'saleId': saleId,
        'prefijo': s.prefijo,
        'numero': s.siguienteNumero,
        'total': total,
        'creadoEn': ahora.millisecondsSinceEpoch,
        'estado': EstadoDocumento.pendiente.name,
        'intentos': 0,
      };
      final id = await _docs.add(txn, doc);
      await _settings.record(storeId).update(txn, {
        'siguienteNumero': s.siguienteNumero + 1,
      });
      return _docFromMap(id, doc);
    });
  }

  @override
  Future<List<PosDocument>> pendientes({required int storeId}) async {
    final snaps = await _docs.find(
      _db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('storeId', storeId),
          Filter.equals('estado', EstadoDocumento.pendiente.name),
        ]),
        sortOrders: [SortOrder('numero')],
      ),
    );
    return [for (final s in snaps) _docFromMap(s.key, s.value)];
  }

  @override
  Future<List<PosDocument>> recientes({
    required int storeId,
    int limite = 20,
  }) async {
    final snaps = await _docs.find(
      _db,
      finder: Finder(
        filter: Filter.equals('storeId', storeId),
        sortOrders: [SortOrder('numero', false)],
        limit: limite,
      ),
    );
    return [for (final s in snaps) _docFromMap(s.key, s.value)];
  }

  @override
  Future<void> actualizar(PosDocument d) => _docs.record(d.id).update(_db, {
    'estado': d.estado.name,
    'intentos': d.intentos,
    'ultimoIntento': d.ultimoIntento?.millisecondsSinceEpoch,
    'cude': d.cude,
    'motivo': d.motivo,
  });

  @override
  Future<List<Outage>> caidas() async {
    final snaps = await _caidas.find(
      _db,
      finder: Finder(sortOrders: [SortOrder('inicio')]),
    );
    return [
      for (final s in snaps)
        Outage(
          id: s.key,
          inicio: DateTime.fromMillisecondsSinceEpoch(s.value['inicio'] as int),
          fin: s.value['fin'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(s.value['fin'] as int),
        ),
    ];
  }

  @override
  Future<void> registrarSinConexion(DateTime ahora) =>
      _db.transaction((txn) async {
        final abierta = await _caidas.findFirst(
          txn,
          finder: Finder(filter: Filter.isNull('fin')),
        );
        if (abierta == null) {
          await _caidas.add(txn, {
            'inicio': ahora.millisecondsSinceEpoch,
            'fin': null,
          });
        }
      });

  @override
  Future<void> registrarConexion(DateTime ahora) =>
      _db.transaction((txn) async {
        final abierta = await _caidas.findFirst(
          txn,
          finder: Finder(filter: Filter.isNull('fin')),
        );
        if (abierta != null) {
          await _caidas.record(abierta.key).update(txn, {
            'fin': ahora.millisecondsSinceEpoch,
          });
        }
      });

  static Map<String, Object?> _settingsToMap(FiscalSettings s) => {
    'motivo': s.motivo.name,
    'nit': s.nit,
    'razonSocial': s.razonSocial,
    'resolucion': s.resolucion,
    'prefijo': s.prefijo,
    'rangoDesde': s.rangoDesde,
    'rangoHasta': s.rangoHasta,
    'siguienteNumero': s.siguienteNumero,
    'activadaEn': s.activadaEn.millisecondsSinceEpoch,
  };

  static FiscalSettings _settingsFromMap(int storeId, Map<String, Object?> m) =>
      FiscalSettings(
        storeId: storeId,
        motivo: MotivoFacturacion.values.byName(m['motivo'] as String),
        nit: m['nit'] as String,
        razonSocial: m['razonSocial'] as String,
        resolucion: m['resolucion'] as String,
        prefijo: m['prefijo'] as String,
        rangoDesde: m['rangoDesde'] as int,
        rangoHasta: m['rangoHasta'] as int,
        siguienteNumero: m['siguienteNumero'] as int,
        activadaEn: DateTime.fromMillisecondsSinceEpoch(m['activadaEn'] as int),
      );

  static PosDocument _docFromMap(int id, Map<String, Object?> m) => PosDocument(
    id: id,
    storeId: m['storeId'] as int,
    saleId: m['saleId'] as int,
    prefijo: m['prefijo'] as String,
    numero: m['numero'] as int,
    total: m['total'] as int,
    creadoEn: DateTime.fromMillisecondsSinceEpoch(m['creadoEn'] as int),
    estado: EstadoDocumento.values.byName(m['estado'] as String),
    intentos: m['intentos'] as int? ?? 0,
    ultimoIntento: m['ultimoIntento'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['ultimoIntento'] as int),
    cude: m['cude'] as String?,
    motivo: m['motivo'] as String?,
  );
}
