/// Por qué el tendero factura electrónicamente. Se pregunta ANTES de activar:
/// quien no está obligado y empieza a facturar queda obligado ante la DIAN
/// (Res. 165 de 2023, art. 8 parágrafo 1).
enum MotivoFacturacion {
  simple('Estoy en el Régimen SIMPLE'),
  responsableIva('Soy responsable de IVA o tengo una sociedad'),
  voluntario('No estoy obligado, pero quiero facturar');

  const MotivoFacturacion(this.label);

  final String label;
}

/// Datos con que la sucursal emite el documento equivalente POS electrónico:
/// NIT, razón social y la resolución de numeración de la DIAN.
class FiscalSettings {
  const FiscalSettings({
    required this.storeId,
    required this.motivo,
    required this.nit,
    required this.razonSocial,
    required this.resolucion,
    required this.prefijo,
    required this.rangoDesde,
    required this.rangoHasta,
    required this.siguienteNumero,
    required this.activadaEn,
  });

  final int storeId;
  final MotivoFacturacion motivo;
  final String nit;
  final String razonSocial;
  final String resolucion;
  final String prefijo;
  final int rangoDesde;
  final int rangoHasta;
  final int siguienteNumero;

  /// Solo las ventas desde aquí llevan documento (no se emite hacia atrás).
  final DateTime activadaEn;

  int get disponibles =>
      siguienteNumero > rangoHasta ? 0 : rangoHasta - siguienteNumero + 1;
}

enum EstadoDocumento { pendiente, aceptado, rechazado }

/// Documento equivalente POS de una venta. Nace PENDIENTE con su número ya
/// reservado; si no hay internet espera en la cola y sale con el MISMO número
/// cuando vuelve la conexión.
class PosDocument {
  const PosDocument({
    required this.id,
    required this.storeId,
    required this.saleId,
    required this.prefijo,
    required this.numero,
    required this.total,
    required this.creadoEn,
    this.estado = EstadoDocumento.pendiente,
    this.intentos = 0,
    this.ultimoIntento,
    this.cude,
    this.motivo,
  });

  final int id;
  final int storeId;
  final int saleId;
  final String prefijo;
  final int numero;

  /// Centavos.
  final int total;
  final DateTime creadoEn;
  final EstadoDocumento estado;
  final int intentos;
  final DateTime? ultimoIntento;

  /// Código único del documento equivalente, cuando la DIAN lo acepta.
  final String? cude;
  final String? motivo;

  String get numeroCompleto => '$prefijo$numero';

  PosDocument copyWith({
    EstadoDocumento? estado,
    int? intentos,
    DateTime? ultimoIntento,
    String? cude,
    String? motivo,
  }) => PosDocument(
    id: id,
    storeId: storeId,
    saleId: saleId,
    prefijo: prefijo,
    numero: numero,
    total: total,
    creadoEn: creadoEn,
    estado: estado ?? this.estado,
    intentos: intentos ?? this.intentos,
    ultimoIntento: ultimoIntento ?? this.ultimoIntento,
    cude: cude ?? this.cude,
    motivo: motivo ?? this.motivo,
  );
}

/// Una caída de conexión, la evidencia que pide la norma para la contingencia.
/// [fin] null = sigue sin conexión.
class Outage {
  const Outage({required this.id, required this.inicio, this.fin});

  final int id;
  final DateTime inicio;
  final DateTime? fin;

  bool get abierta => fin == null;
}
