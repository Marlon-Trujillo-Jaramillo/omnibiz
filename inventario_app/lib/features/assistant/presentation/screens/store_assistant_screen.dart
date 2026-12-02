import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/assistant/domain/store_assistant.dart';
import 'package:inventario_app/features/assistant/presentation/providers/store_assistant_notifier.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Chat con el asistente de la tienda. Responde con los datos del celular,
/// sin internet. El micrófono es el dictado del teclado del teléfono.
class StoreAssistantScreen extends ConsumerStatefulWidget {
  const StoreAssistantScreen({super.key});

  @override
  ConsumerState<StoreAssistantScreen> createState() =>
      _StoreAssistantScreenState();
}

class _StoreAssistantScreenState extends ConsumerState<StoreAssistantScreen> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _enviar([String? sugerencia]) {
    final texto = sugerencia ?? _texto.text;
    if (texto.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    _texto.clear();
    ref.read(storeAssistantProvider.notifier).preguntar(texto);
  }

  void _bajarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final reducir = MediaQuery.of(context).disableAnimations;
      final destino = _scroll.position.maxScrollExtent;
      if (reducir) {
        _scroll.jumpTo(destino);
      } else {
        _scroll.animateTo(
          destino,
          duration: OmniMotion.base,
          curve: OmniMotion.standard,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(storeAssistantProvider);
    ref.listen(
      storeAssistantProvider.select((s) => s.mensajes.length),
      (_, __) => _bajarAlFinal(),
    );

    return OmniLargeTitleScaffold(
      title: 'Asistente',
      body: OmniResponsiveCenter(
        child: Column(
          children: [
            Expanded(
              child: state.mensajes.isEmpty
                  ? _Bienvenida(habilitado: !state.pensando, onElegir: _enviar)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(OmniSpacing.base),
                      itemCount:
                          state.mensajes.length + (state.pensando ? 1 : 0),
                      itemBuilder: (_, i) => i < state.mensajes.length
                          ? _Burbuja(mensaje: state.mensajes[i])
                          : const _Pensando(),
                    ),
            ),
            _CajaTexto(
              controller: _texto,
              habilitado: !state.pensando,
              onEnviar: _enviar,
            ),
          ],
        ),
      ),
    );
  }
}

class _Bienvenida extends StatelessWidget {
  const _Bienvenida({required this.habilitado, required this.onElegir});

  final bool habilitado;
  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(OmniSpacing.xl),
      child: Column(
        children: [
          const OmniEmptyState(
            icon: LucideIcons.messageCircle,
            title: 'Pregúntale a tu tienda',
            subtitle:
                'Respondo con los datos de este celular, sin internet: '
                'ventas, lo que se está acabando, el fiado y qué pedir.',
          ),
          const SizedBox(height: OmniSpacing.base),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: OmniSpacing.sm,
            runSpacing: OmniSpacing.sm,
            children: [
              for (final e in StoreAssistant.ejemplos)
                OmniSelectableChip(
                  label: e,
                  selected: false,
                  onTap: habilitado ? () => onElegir(e) : () {},
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.mensaje});

  final MensajeAsistente mensaje;

  /// Como en un chat: la burbuja no pasa del 80 % del ancho.
  static const _anchoRelativo = 0.8;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final propio = mensaje.delTendero;
    return Padding(
      padding: const EdgeInsets.only(bottom: OmniSpacing.sm),
      child: Align(
        alignment: propio ? Alignment.centerRight : Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (context, constraints) => ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth * _anchoRelativo,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: propio ? c.primaryBg : c.bgSurface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(OmniRadius.lg),
                  topRight: const Radius.circular(OmniRadius.lg),
                  bottomLeft: Radius.circular(
                    propio ? OmniRadius.lg : OmniRadius.xs,
                  ),
                  bottomRight: Radius.circular(
                    propio ? OmniRadius.xs : OmniRadius.lg,
                  ),
                ),
                boxShadow: propio ? null : c.cardShadow,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: OmniSpacing.base,
                  vertical: OmniSpacing.md,
                ),
                child: SelectableText(
                  mensaje.texto,
                  style: context.text.bodyMd.copyWith(color: c.textPrimary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pensando extends StatelessWidget {
  const _Pensando();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'El asistente está buscando la respuesta',
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: OmniSpacing.sm),
          child: Text(
            'Buscando…',
            style: context.text.bodySm.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CajaTexto extends StatelessWidget {
  const _CajaTexto({
    required this.controller,
    required this.habilitado,
    required this.onEnviar,
  });

  final TextEditingController controller;
  final bool habilitado;
  final VoidCallback onEnviar;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(OmniSpacing.base),
        child: Row(
          children: [
            Expanded(
              child: OmniTextField(
                controller: controller,
                hint: 'Escribe o dicta tu pregunta…',
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onEnviar(),
              ),
            ),
            const SizedBox(width: OmniSpacing.sm),
            IconButton.filled(
              tooltip: 'Enviar',
              onPressed: habilitado ? onEnviar : null,
              iconSize: OmniSizes.iconMd,
              constraints: const BoxConstraints(
                minWidth: OmniSizes.minTouch,
                minHeight: OmniSizes.minTouch,
              ),
              icon: const Icon(LucideIcons.send),
            ),
          ],
        ),
      ),
    );
  }
}
