import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/invoicing/domain/contingencia.dart';
import 'package:inventario_app/features/invoicing/domain/invoicing_entities.dart';
import 'package:inventario_app/features/invoicing/presentation/providers/invoicing_providers.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Ajustes › Facturación electrónica (documento equivalente POS). Apagada por
/// defecto: quien no está obligado y empieza a facturar queda obligado ante la
/// DIAN, así que se pide el motivo y una confirmación antes de activarla.
class InvoicingSection extends ConsumerWidget {
  const InvoicingSection({super.key});

  Future<void> _editar(
    BuildContext context,
    WidgetRef ref,
    FiscalSettings? actual,
  ) async {
    final storeId = ref.read(currentStoreProvider);
    if (storeId == null) return;
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _ActivarDialog(storeId: storeId, actual: actual),
    );
    if (guardado == true) {
      ref
        ..invalidate(fiscalSettingsProvider)
        ..invalidate(contingenciaProvider);
    }
  }

  Future<void> _desactivar(BuildContext context, WidgetRef ref) async {
    final ok = await OmniConfirmDialog.show(
      context,
      title: 'Desactivar la facturación',
      body:
          'Las ventas dejarán de generar documento POS. Los ya emitidos se '
          'conservan. Si estás obligado a facturar, no la desactives.',
      confirmLabel: 'Desactivar',
      destructive: true,
    );
    final storeId = ref.read(currentStoreProvider);
    if (!ok || storeId == null) return;
    await ref.read(invoicingRepositoryProvider).disable(storeId: storeId);
    ref
      ..invalidate(fiscalSettingsProvider)
      ..invalidate(contingenciaProvider);
  }

  Future<void> _enviar(BuildContext context, WidgetRef ref) async {
    final storeId = ref.read(currentStoreProvider);
    if (storeId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final r = await ref
        .read(colaFacturacionProvider)
        .enviarPendientes(storeId: storeId);
    ref
      ..invalidate(contingenciaProvider)
      ..invalidate(documentosRecientesProvider);
    messenger.showOmni(
      r.sinConexion
          ? 'Sin conexión: ${r.pendientes} siguen en cola. Puedes seguir vendiendo.'
          : r.aceptados == 0 && r.rechazados == 0
          ? 'No hay documentos pendientes'
          : '${r.aceptados} enviados${r.rechazados > 0 ? ', ${r.rechazados} rechazados' : ''}',
      tone: r.sinConexion ? OmniTone.warning : OmniTone.success,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(fiscalSettingsProvider);
    final estado = ref.watch(contingenciaProvider).valueOrNull;
    final recientes =
        ref.watch(documentosRecientesProvider).valueOrNull ?? const [];
    final transmisor = ref.watch(transmisorPosProvider);

    return settings.when(
      loading: () => const OmniSkeletonTile(),
      error: (_, __) => const OmniBanner(
        tone: OmniTone.danger,
        message: 'No se pudo leer la facturación electrónica.',
      ),
      data: (s) => s == null
          ? OmniCard(
              child: Row(
                children: [
                  OmniIconAvatar(
                    icon: LucideIcons.fileText,
                    color: c.primaryText,
                    background: c.primaryBg,
                  ),
                  const SizedBox(width: OmniSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Desactivada', style: context.text.rowTitle),
                        Text(
                          'Actívala solo si estás obligado a facturar (SIMPLE '
                          'o responsable de IVA) o lo confirmaste con tu contador.',
                          style: context.text.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: OmniSpacing.sm),
                  OmniButton(
                    label: 'Activar',
                    size: OmniButtonSize.sm,
                    onPressed: () => _editar(context, ref, null),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (transmisor.simulado) ...[
                  const OmniBanner(
                    tone: OmniTone.warning,
                    title: 'Modo de prueba',
                    message:
                        'Los documentos se simulan: no se envía nada a la DIAN.',
                  ),
                  const SizedBox(height: OmniSpacing.sm),
                ],
                OmniCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Fila(
                        icono: LucideIcons.hash,
                        titulo:
                            'Próximo documento ${s.prefijo}${s.siguienteNumero}',
                        detalle:
                            'Quedan ${s.disponibles} del rango · ${s.razonSocial}',
                      ),
                      const Divider(indent: OmniSpacing.base),
                      _Fila(
                        icono: LucideIcons.send,
                        titulo: _textoEstado(estado),
                        detalle:
                            'Sin internet puedes seguir vendiendo: hay 48 h desde que vuelve la conexión para enviarlos.',
                        accion: OmniButton(
                          label: 'Enviar',
                          size: OmniButtonSize.sm,
                          variant: OmniButtonVariant.secondary,
                          onPressed: () => _enviar(context, ref),
                        ),
                      ),
                      if (transmisor.simulado) ...[
                        const Divider(indent: OmniSpacing.base),
                        SwitchListTile(
                          value: transmisor.sinConexion,
                          onChanged: (v) {
                            HapticFeedback.lightImpact();
                            ref
                                    .read(simularSinConexionProvider.notifier)
                                    .state =
                                v;
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: OmniSpacing.base,
                          ),
                          title: Text(
                            'Simular sin internet',
                            style: context.text.rowTitle,
                          ),
                          subtitle: Text(
                            'Para ver la cola: vende, y luego vuelve a activar la conexión.',
                            style: context.text.caption,
                          ),
                        ),
                      ],
                      for (final d in recientes.take(5)) ...[
                        const Divider(indent: OmniSpacing.base),
                        _Fila(
                          icono: d.estado == EstadoDocumento.aceptado
                              ? LucideIcons.circleCheck
                              : d.estado == EstadoDocumento.rechazado
                              ? LucideIcons.circleX
                              : LucideIcons.clock,
                          titulo: d.numeroCompleto,
                          detalle: switch (d.estado) {
                            EstadoDocumento.aceptado => 'Aceptado',
                            EstadoDocumento.rechazado =>
                              'Rechazado: ${d.motivo ?? ''}',
                            EstadoDocumento.pendiente =>
                              'En cola${d.intentos > 0 ? ' · ${d.intentos} intentos' : ''}',
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: OmniSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OmniButton(
                      label: 'Editar datos',
                      size: OmniButtonSize.sm,
                      variant: OmniButtonVariant.ghost,
                      onPressed: () => _editar(context, ref, s),
                    ),
                    const SizedBox(width: OmniSpacing.sm),
                    OmniButton(
                      label: 'Desactivar',
                      size: OmniButtonSize.sm,
                      variant: OmniButtonVariant.ghost,
                      onPressed: () => _desactivar(context, ref),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  static String _textoEstado(EstadoContingencia? e) {
    if (e == null || e.pendientes == 0) return 'Todo enviado';
    return switch (e.nivel) {
      NivelContingencia.sinConexion =>
        '${e.pendientes} en cola · sin conexión ${_hace(e.horasSinConexion)}',
      NivelContingencia.vencida =>
        '${e.pendientes} en cola · venció el plazo de 48 h',
      _ => '${e.pendientes} en cola · quedan ${e.horasRestantes} h',
    };
  }
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.icono,
    required this.titulo,
    required this.detalle,
    this.accion,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(OmniSpacing.base),
      child: Row(
        children: [
          Icon(icono, size: OmniSizes.iconMd, color: c.textSecondary),
          const SizedBox(width: OmniSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: context.text.rowTitle),
                Text(detalle, style: context.text.caption),
              ],
            ),
          ),
          if (accion != null) ...[
            const SizedBox(width: OmniSpacing.sm),
            accion!,
          ],
        ],
      ),
    );
  }
}

/// Activar o editar: motivo (con su advertencia), confirmación y datos de la
/// resolución de numeración.
class _ActivarDialog extends ConsumerStatefulWidget {
  const _ActivarDialog({required this.storeId, this.actual});

  final int storeId;
  final FiscalSettings? actual;

  @override
  ConsumerState<_ActivarDialog> createState() => _ActivarDialogState();
}

class _ActivarDialogState extends ConsumerState<_ActivarDialog> {
  final _formKey = GlobalKey<FormState>();
  late MotivoFacturacion? _motivo = widget.actual?.motivo;
  late bool _confirmado = widget.actual != null;
  late final _nit = TextEditingController(text: widget.actual?.nit);
  late final _razon = TextEditingController(text: widget.actual?.razonSocial);
  late final _resolucion = TextEditingController(
    text: widget.actual?.resolucion,
  );
  late final _prefijo = TextEditingController(text: widget.actual?.prefijo);
  late final _desde = TextEditingController(
    text: (widget.actual?.rangoDesde ?? 1).toString(),
  );
  late final _hasta = TextEditingController(
    text: widget.actual?.rangoHasta.toString(),
  );
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nit, _razon, _resolucion, _prefijo, _desde, _hasta]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate() || _motivo == null || !_confirmado) {
      setState(() {});
      return;
    }
    setState(() => _guardando = true);
    await ref
        .read(invoicingRepositoryProvider)
        .saveSettings(
          FiscalSettings(
            storeId: widget.storeId,
            motivo: _motivo!,
            nit: _nit.text.trim(),
            razonSocial: _razon.text.trim(),
            resolucion: _resolucion.text.trim(),
            prefijo: _prefijo.text.trim().toUpperCase(),
            rangoDesde: int.parse(_desde.text.trim()),
            rangoHasta: int.parse(_hasta.text.trim()),
            siguienteNumero: int.parse(_desde.text.trim()),
            activadaEn: DateTime.now(),
          ),
        );
    if (mounted) Navigator.of(context).pop(true);
  }

  String? _requerido(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Obligatorio' : null;

  @override
  Widget build(BuildContext context) {
    return OmniDialog(
      title: 'Facturación electrónica',
      subtitle: 'Documento equivalente POS de la DIAN',
      icon: LucideIcons.fileText,
      actions: OmniDialogActions(
        onCancel: () => Navigator.of(context).pop(false),
        onConfirm: _guardando ? () {} : _guardar,
        confirmLabel: widget.actual == null ? 'Activar' : 'Guardar',
        loading: _guardando,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('¿Por qué vas a facturar?', style: context.text.label),
            const SizedBox(height: OmniSpacing.xs),
            RadioGroup<MotivoFacturacion>(
              groupValue: _motivo,
              onChanged: (v) => setState(() => _motivo = v),
              child: Column(
                children: [
                  for (final m in MotivoFacturacion.values)
                    RadioListTile<MotivoFacturacion>(
                      value: m,
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.label, style: context.text.bodyMd),
                    ),
                ],
              ),
            ),
            if (_motivo == MotivoFacturacion.voluntario)
              const OmniBanner(
                tone: OmniTone.warning,
                message:
                    'Si empiezas a facturar sin estar obligado, ante la DIAN '
                    'quedas obligado a seguir haciéndolo (Res. 165 de 2023, '
                    'art. 8). Confírmalo con tu contador.',
              ),
            CheckboxListTile(
              value: _confirmado,
              onChanged: (v) => setState(() => _confirmado = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'Confirmo que es mi caso (lo revisé con mi contador)',
                style: context.text.bodySm,
              ),
            ),
            if (_motivo == null || !_confirmado)
              Text(
                'Elige el motivo y confirma para activar.',
                style: context.text.caption.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            const SizedBox(height: OmniSpacing.md),
            OmniTextField(
              controller: _nit,
              label: 'NIT o cédula',
              validator: _requerido,
            ),
            const SizedBox(height: OmniSpacing.sm),
            OmniTextField(
              controller: _razon,
              label: 'Nombre o razón social',
              validator: _requerido,
            ),
            const SizedBox(height: OmniSpacing.sm),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: OmniTextField(
                    controller: _resolucion,
                    label: 'Resolución DIAN',
                    keyboardType: TextInputType.number,
                    validator: _requerido,
                  ),
                ),
                const SizedBox(width: OmniSpacing.sm),
                Expanded(
                  child: OmniTextField(
                    controller: _prefijo,
                    label: 'Prefijo',
                    validator: _requerido,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OmniSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OmniTextField(
                    controller: _desde,
                    label: 'Desde',
                    keyboardType: TextInputType.number,
                    tabularDigits: true,
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? 0) < 1 ? 'Inválido' : null,
                  ),
                ),
                const SizedBox(width: OmniSpacing.sm),
                Expanded(
                  child: OmniTextField(
                    controller: _hasta,
                    label: 'Hasta',
                    keyboardType: TextInputType.number,
                    tabularDigits: true,
                    validator: (v) {
                      final hasta = int.tryParse(v ?? '') ?? 0;
                      final desde = int.tryParse(_desde.text) ?? 1;
                      return hasta < desde ? 'Debe ser ≥ desde' : null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso en el panel cuando hay documentos por enviar: el plazo legal es de
/// 48 h desde que vuelve la conexión.
class ContingenciaBanner extends ConsumerWidget {
  const ContingenciaBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(contingenciaProvider).valueOrNull;
    if (e == null || e.pendientes == 0 || e.nivel == NivelContingencia.alDia) {
      return const SizedBox.shrink();
    }
    final (tone, mensaje) = switch (e.nivel) {
      NivelContingencia.sinConexion => (
        OmniTone.info,
        'Sin conexión ${_hace(e.horasSinConexion)}: ${e.pendientes} documentos '
            'esperan. Puedes seguir vendiendo.',
      ),
      NivelContingencia.aviso => (
        OmniTone.warning,
        '${e.pendientes} documentos por enviar a la DIAN. Quedan ${e.horasRestantes} h.',
      ),
      NivelContingencia.urgente => (
        OmniTone.danger,
        'Urgente: ${e.pendientes} documentos sin enviar. Quedan ${e.horasRestantes} h.',
      ),
      _ => (
        OmniTone.danger,
        'Venció el plazo de 48 h para ${e.pendientes} documentos. Envíalos ya.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: OmniSpacing.md),
      child: OmniBanner(tone: tone, message: mensaje),
    );
  }
}

String _hace(int? horas) =>
    horas == null || horas < 1 ? 'hace menos de 1 h' : 'hace $horas h';
