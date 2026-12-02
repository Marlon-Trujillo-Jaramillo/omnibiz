import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';

/// Qué tan urgente es transmitir lo pendiente.
enum NivelContingencia { alDia, sinConexion, aviso, urgente, vencida }

class EstadoContingencia {
  const EstadoContingencia({
    required this.nivel,
    required this.pendientes,
    this.horasRestantes,
    this.horasSinConexion,
  });

  final NivelContingencia nivel;
  final int pendientes;

  /// Hasta el límite de 48 h del documento más antiguo (null si no aplica).
  final int? horasRestantes;

  /// Si la conexión sigue caída, desde cuándo.
  final int? horasSinConexion;
}

/// Regla de contingencia del documento equivalente POS (Res. 165 de 2023,
/// art. 37 num. 2.2): con fallas propias se puede seguir vendiendo, y hay
/// **48 horas desde que se supera la falla** para transmitir. Aquí:
/// - Documento creado durante (o antes de) una caída ya superada: el plazo
///   corre desde el fin de esa caída.
/// - Conexión todavía caída: el plazo aún no corre; se avisa cuánto lleva.
/// - Sin caída registrada (aún no se intentó enviar): conservador, desde que
///   se creó el documento.
///
/// Avisa a las 24 h y en urgente a las 40 h, para no llegar al límite.
abstract final class Contingencia {
  static const plazo = Duration(hours: 48);
  static const aviso = Duration(hours: 24);
  static const urgente = Duration(hours: 40);

  static EstadoContingencia evaluar({
    required List<PosDocument> pendientes,
    required List<Outage> caidas,
    required DateTime ahora,
  }) {
    final abiertos = pendientes
        .where((d) => d.estado == EstadoDocumento.pendiente)
        .toList();
    if (abiertos.isEmpty) {
      return const EstadoContingencia(
        nivel: NivelContingencia.alDia,
        pendientes: 0,
      );
    }
    final abierta = caidas.where((c) => c.abierta).firstOrNull;
    if (abierta != null) {
      return EstadoContingencia(
        nivel: NivelContingencia.sinConexion,
        pendientes: abiertos.length,
        horasSinConexion: ahora.difference(abierta.inicio).inHours,
      );
    }

    var peor = Duration.zero;
    for (final d in abiertos) {
      final desde = _inicioDelPlazo(d, caidas);
      final transcurrido = ahora.difference(desde);
      if (transcurrido > peor) peor = transcurrido;
    }
    final nivel = peor >= plazo
        ? NivelContingencia.vencida
        : peor >= urgente
        ? NivelContingencia.urgente
        : peor >= aviso
        ? NivelContingencia.aviso
        : NivelContingencia.alDia;
    return EstadoContingencia(
      nivel: nivel,
      pendientes: abiertos.length,
      horasRestantes: (plazo - peor).inHours.clamp(0, plazo.inHours),
    );
  }

  /// El fin de la primera caída que terminó después de crear el documento.
  static DateTime _inicioDelPlazo(PosDocument d, List<Outage> caidas) {
    final cerradas =
        caidas
            .where((c) => c.fin != null && !c.fin!.isBefore(d.creadoEn))
            .toList()
          ..sort((a, b) => a.fin!.compareTo(b.fin!));
    return cerradas.isEmpty ? d.creadoEn : cerradas.first.fin!;
  }
}
