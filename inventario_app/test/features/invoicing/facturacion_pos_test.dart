import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/features/invoicing/data/sembast_invoicing_repository.dart';
import 'package:inventario_app/features/invoicing/data/transmisor_simulado.dart';
import 'package:inventario_app/features/invoicing/domain/cola_facturacion.dart';
import 'package:inventario_app/features/invoicing/domain/contingencia.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:sembast/sembast_memory.dart';

final _t0 = DateTime(2026, 12, 2, 9);

FiscalSettings _settings({int desde = 1, int hasta = 100}) => FiscalSettings(
  storeId: 1,
  motivo: MotivoFacturacion.simple,
  nit: '900123456-7',
  razonSocial: 'Tienda Doña Rosa',
  resolucion: '18760000001',
  prefijo: 'POS',
  rangoDesde: desde,
  rangoHasta: hasta,
  siguienteNumero: desde,
  activadaEn: _t0,
);

PosDocument _doc(DateTime creado) => PosDocument(
  id: 1,
  storeId: 1,
  saleId: 1,
  prefijo: 'POS',
  numero: 1,
  total: 1000,
  creadoEn: creado,
);

void main() {
  group('Contingencia (48 h desde que vuelve la conexión)', () {
    test('sin pendientes está al día', () {
      final e = Contingencia.evaluar(
        pendientes: const [],
        caidas: const [],
        ahora: _t0,
      );
      expect(e.nivel, NivelContingencia.alDia);
    });

    test('con la conexión caída el plazo aún no corre', () {
      final e = Contingencia.evaluar(
        pendientes: [_doc(_t0)],
        caidas: [Outage(id: 1, inicio: _t0)],
        ahora: _t0.add(const Duration(hours: 30)),
      );
      expect(e.nivel, NivelContingencia.sinConexion);
      expect(e.horasSinConexion, 30);
    });

    test(
      'el plazo corre desde el fin de la caída: aviso, urgente y vencida',
      () {
        final vuelve = _t0.add(const Duration(hours: 10));
        EstadoContingencia a(int horas) => Contingencia.evaluar(
          pendientes: [_doc(_t0)],
          caidas: [Outage(id: 1, inicio: _t0, fin: vuelve)],
          ahora: vuelve.add(Duration(hours: horas)),
        );
        expect(a(5).nivel, NivelContingencia.alDia);
        expect(a(5).horasRestantes, 43);
        expect(a(24).nivel, NivelContingencia.aviso);
        expect(a(40).nivel, NivelContingencia.urgente);
        expect(a(48).nivel, NivelContingencia.vencida);
      },
    );
  });

  group('Cola de facturación (base en memoria)', () {
    late SembastInvoicingRepository repo;
    late TransmisorSimulado transmisor;
    late ColaFacturacion cola;
    var ahora = _t0;

    setUp(() async {
      final db = await databaseFactoryMemory.openDatabase(
        'facturacion_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      addTearDown(db.close);
      repo = SembastInvoicingRepository(db);
      transmisor = TransmisorSimulado();
      ahora = _t0;
      cola = ColaFacturacion(
        repository: repo,
        transmisor: transmisor,
        reloj: () => ahora,
      );
    });

    test('sin facturación activa no emite nada', () async {
      expect(
        await cola.emitirParaVenta(storeId: 1, saleId: 1, total: 100),
        isNull,
      );
    });

    test(
      'numera en orden, sin huecos, y la misma venta no se numera dos veces',
      () async {
        await repo.saveSettings(_settings());
        final a = await cola.emitirParaVenta(
          storeId: 1,
          saleId: 10,
          total: 100,
        );
        final b = await cola.emitirParaVenta(
          storeId: 1,
          saleId: 11,
          total: 200,
        );
        final otraVez = await cola.emitirParaVenta(
          storeId: 1,
          saleId: 10,
          total: 100,
        );
        expect([a!.numero, b!.numero], [1, 2]);
        expect(otraVez!.numero, 1);
        expect((await repo.settings(storeId: 1))!.siguienteNumero, 3);
      },
    );

    test('ventas simultáneas nunca repiten número', () async {
      await repo.saveSettings(_settings());
      final docs = await Future.wait([
        for (var i = 0; i < 20; i++)
          cola.emitirParaVenta(storeId: 1, saleId: 100 + i, total: 100),
      ]);
      expect(docs.map((d) => d!.numero).toSet(), hasLength(20));
    });

    test('se acaba el rango: no emite y no se pasa del tope', () async {
      await repo.saveSettings(_settings(desde: 1, hasta: 1));
      expect(
        await cola.emitirParaVenta(storeId: 1, saleId: 1, total: 1),
        isNotNull,
      );
      expect(
        await cola.emitirParaVenta(storeId: 1, saleId: 2, total: 1),
        isNull,
      );
    });

    test(
      'sin internet quedan en cola y salen con el mismo número al volver',
      () async {
        await repo.saveSettings(_settings());
        await cola.emitirParaVenta(storeId: 1, saleId: 1, total: 100);
        await cola.emitirParaVenta(storeId: 1, saleId: 2, total: 100);

        transmisor.sinConexion = true;
        final caido = await cola.enviarPendientes(storeId: 1);
        expect(caido.sinConexion, isTrue);
        expect(caido.pendientes, 2);
        expect((await repo.caidas()).single.abierta, isTrue);

        ahora = _t0.add(const Duration(hours: 3));
        transmisor.sinConexion = false;
        final vuelto = await cola.enviarPendientes(storeId: 1);
        expect(vuelto.aceptados, 2);
        expect(await repo.pendientes(storeId: 1), isEmpty);
        final recientes = await repo.recientes(storeId: 1);
        expect(recientes.map((d) => d.numeroCompleto), ['POS2', 'POS1']);
        expect(
          recientes.every((d) => d.cude != null && d.cude!.length == 96),
          isTrue,
        );
        final caida = (await repo.caidas()).single;
        expect(
          caida.fin,
          ahora,
          reason: 'la caída queda registrada como evidencia',
        );
      },
    );

    test(
      'editar los datos con el mismo prefijo no reinicia la numeración',
      () async {
        await repo.saveSettings(_settings());
        await cola.emitirParaVenta(storeId: 1, saleId: 1, total: 100);
        final editado = await repo.saveSettings(_settings());
        expect(editado.siguienteNumero, 2);
      },
    );
  });
}
