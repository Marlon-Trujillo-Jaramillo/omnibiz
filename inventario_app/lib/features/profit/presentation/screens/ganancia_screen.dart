import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/utils/money.dart';
import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:inventario_app/features/profit/domain/resumen_ganancia.dart';
import 'package:inventario_app/features/profit/presentation/providers/ganancia_providers.dart';
import 'package:inventario_app/shared/providers/currency_provider.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const _meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', //
  'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

/// Cuánto gana de verdad la tienda en el mes: ventas − costo de lo vendido −
/// gastos, y qué productos dejan plata.
class GananciaScreen extends ConsumerWidget {
  const GananciaScreen({super.key});

  static const _ancho = OmniBreakpoints.tablet + OmniSpacing.xxxl * 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resumen = ref.watch(resumenGananciaProvider);
    return OmniLargeTitleScaffold(
      title: 'Ganancia',
      maxWidth: _ancho,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const _NuevoGastoDialog(),
        ),
        icon: const Icon(LucideIcons.receipt),
        label: const Text('Anotar gasto'),
      ),
      body: OmniResponsiveCenter(
        maxWidth: _ancho,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            OmniSpacing.base,
            OmniSpacing.sm,
            OmniSpacing.base,
            OmniSpacing.xxxl * 2,
          ),
          children: [
            const _SelectorMes(),
            const SizedBox(height: OmniSpacing.md),
            resumen.when(
              loading: () => const OmniSkeletonCard(),
              error: (_, __) => const OmniBanner(
                tone: OmniTone.danger,
                message: 'No se pudo calcular la ganancia.',
              ),
              data: (r) => _Contenido(resumen: r),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectorMes extends ConsumerWidget {
  const _SelectorMes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = ref.watch(mesGananciaProvider);
    final hoy = DateTime.now();
    final esActual = mes.year == hoy.year && mes.month == hoy.month;
    void mover(int delta) {
      HapticFeedback.selectionClick();
      ref.read(mesGananciaProvider.notifier).state = DateTime(
        mes.year,
        mes.month + delta,
      );
    }

    return Row(
      children: [
        IconButton(
          tooltip: 'Mes anterior',
          onPressed: () => mover(-1),
          icon: const Icon(LucideIcons.chevronLeft),
        ),
        Expanded(
          child: Text(
            '${_meses[mes.month - 1]} ${mes.year}',
            textAlign: TextAlign.center,
            style: context.text.headingSm,
          ),
        ),
        IconButton(
          tooltip: 'Mes siguiente',
          onPressed: esActual ? null : () => mover(1),
          icon: const Icon(LucideIcons.chevronRight),
        ),
      ],
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.resumen});
  final ResumenGanancia resumen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = resumen;
    final c = context.colors;
    final gana = r.gananciaReal >= 0;
    final gastos = ref.watch(gastosDelMesProvider).valueOrNull ?? const [];
    final mes = ref.watch(mesGananciaProvider);
    final hoy = DateTime.now();
    final enCurso = mes.year == hoy.year && mes.month == hoy.month;
    final peores = r.productos.reversed
        .where((p) => !p.sinCosto && p.margen < 0.15)
        .take(5)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ganancia real del mes', style: context.text.label),
              const SizedBox(height: OmniSpacing.xs),
              Text(
                ref.formatMoney(r.gananciaReal),
                style: context.text.priceXl.copyWith(
                  color: gana ? c.success : c.danger,
                ),
              ),
              const SizedBox(height: OmniSpacing.xs),
              Text(
                r.ventas == 0
                    ? 'Aún no hay ventas este mes.'
                    : gana
                    ? 'De cada \$100 que vendes te quedan '
                          '\$${(r.gananciaReal * 100 / r.ventas).round()} '
                          'después de pagar mercancía y gastos.'
                    : enCurso
                    ? 'Mes en curso (día ${hoy.day}): los gastos fijos ya se '
                          'pagaron y las ventas apenas van sumando.'
                    : 'Los gastos y la mercancía superaron lo que dejaron las ventas.',
                style: context.text.caption,
              ),
              const SizedBox(height: OmniSpacing.base),
              _Linea('Ventas (${r.numeroVentas})', r.ventas),
              _Linea('− Costo de la mercancía vendida', -r.costoVendido),
              _Linea(
                '= Utilidad bruta (${(r.margenBruto * 100).round()} %)',
                r.utilidadBruta,
                fuerte: true,
              ),
              _Linea('− Gastos del negocio', -r.gastos),
              const Divider(),
              _Linea('= Ganancia real', r.gananciaReal, fuerte: true),
            ],
          ),
        ),
        if (r.lineasSinCosto > 0) ...[
          const SizedBox(height: OmniSpacing.md),
          OmniBanner(
            tone: OmniTone.warning,
            title: 'Faltan costos',
            message:
                '${r.lineasSinCosto} productos vendidos no tienen precio de '
                'costo. Agrégalo en Inventario para que la ganancia sea exacta.',
          ),
        ],
        const SizedBox(height: OmniSpacing.xl),
        const OmniSectionHeader(title: 'Gastos del mes'),
        const SizedBox(height: OmniSpacing.sm),
        if (gastos.isEmpty)
          const OmniCard(
            child: OmniEmptyState(
              compact: true,
              icon: LucideIcons.receipt,
              title: 'Sin gastos anotados',
              subtitle:
                  'Anota arriendo, servicios y nómina para ver lo que '
                  'de verdad te queda.',
            ),
          )
        else
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, g) in gastos.indexed) ...[
                  if (i > 0) const Divider(indent: OmniSpacing.base),
                  _FilaGasto(gasto: g),
                ],
              ],
            ),
          ),
        const SizedBox(height: OmniSpacing.xl),
        const OmniSectionHeader(
          title: 'Lo que más plata deja',
          subtitle: 'Ganancia por producto en el mes',
        ),
        const SizedBox(height: OmniSpacing.sm),
        _ListaMargen(productos: r.productos.take(8).toList()),
        if (peores.isNotEmpty) ...[
          const SizedBox(height: OmniSpacing.xl),
          const OmniSectionHeader(
            title: 'Dejan poco',
            subtitle: 'Menos del 15 % de margen: revisa precio o proveedor',
          ),
          const SizedBox(height: OmniSpacing.sm),
          _ListaMargen(productos: peores),
        ],
      ],
    );
  }
}

class _Linea extends ConsumerWidget {
  const _Linea(this.texto, this.valor, {this.fuerte = false});
  final String texto;
  final int valor;
  final bool fuerte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estilo = fuerte
        ? context.text.bodyMd.copyWith(fontWeight: FontWeight.w600)
        : context.text.bodySm;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: OmniSpacing.xxs),
      child: Row(
        children: [
          Expanded(child: Text(texto, style: estilo)),
          Text(ref.formatMoney(valor), style: estilo.tabular),
        ],
      ),
    );
  }
}

class _FilaGasto extends ConsumerWidget {
  const _FilaGasto({required this.gasto});
  final Gasto gasto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = gasto;
    return ListTile(
      contentPadding: const EdgeInsets.only(
        left: OmniSpacing.base,
        right: OmniSpacing.xs,
      ),
      title: Text(g.categoria.corto, style: context.text.rowTitle),
      subtitle: Text(
        '${g.fecha.day} ${_meses[g.fecha.month - 1].substring(0, 3).toLowerCase()}'
        '${g.nota == null || g.nota!.isEmpty ? '' : ' · ${g.nota}'}',
        style: context.text.caption,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(ref.formatMoney(g.monto), style: context.text.moneySm),
          IconButton(
            tooltip: 'Eliminar gasto',
            icon: Icon(
              LucideIcons.trash2,
              size: OmniSizes.iconSm,
              color: context.colors.textMuted,
            ),
            onPressed: () async {
              final ok = await OmniConfirmDialog.show(
                context,
                title: 'Eliminar gasto',
                body:
                    '¿Eliminar ${g.categoria.corto.toLowerCase()} de '
                    '${ref.formatMoney(g.monto)}?',
                confirmLabel: 'Eliminar',
                destructive: true,
              );
              if (!ok) return;
              await ref.read(gastosRepositoryProvider).eliminar(g.id);
              ref.invalidate(gastosDelMesProvider);
            },
          ),
        ],
      ),
    );
  }
}

class _ListaMargen extends ConsumerWidget {
  const _ListaMargen({required this.productos});
  final List<MargenProducto> productos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productos.isEmpty) {
      return const OmniCard(
        child: OmniEmptyState(
          compact: true,
          icon: LucideIcons.package,
          title: 'Sin ventas en este mes',
        ),
      );
    }
    return OmniCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, p) in productos.indexed) ...[
            if (i > 0) const Divider(indent: OmniSpacing.base),
            Padding(
              padding: const EdgeInsets.all(OmniSpacing.base),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.nombre, style: context.text.rowTitle),
                        Text(
                          '${p.unidades} vendidos · '
                          '${ref.formatMoney(p.ingresos)} en ventas',
                          style: context.text.caption.tabular,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: OmniSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        ref.formatMoney(p.ganancia),
                        style: context.text.moneySm,
                      ),
                      p.sinCosto
                          ? const OmniTag(
                              label: 'Sin costo',
                              tone: OmniTone.warning,
                            )
                          : OmniTag(
                              label: '${(p.margen * 100).round()} %',
                              tone: p.margen < 0.15
                                  ? OmniTone.danger
                                  : OmniTone.success,
                            ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NuevoGastoDialog extends ConsumerStatefulWidget {
  const _NuevoGastoDialog();

  @override
  ConsumerState<_NuevoGastoDialog> createState() => _NuevoGastoDialogState();
}

class _NuevoGastoDialogState extends ConsumerState<_NuevoGastoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  CategoriaGasto _categoria = CategoriaGasto.arriendo;
  bool _guardando = false;

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar(int storeId) async {
    if (_guardando || !_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);
    final mes = ref.read(mesGananciaProvider);
    final hoy = DateTime.now();
    // Si se mira un mes pasado, el gasto queda en ese mes.
    final fecha = mes.year == hoy.year && mes.month == hoy.month
        ? hoy
        : DateTime(mes.year, mes.month + 1, 0, 12);
    await ref
        .read(gastosRepositoryProvider)
        .agregar(
          Gasto(
            id: 0,
            storeId: storeId,
            categoria: _categoria,
            monto: Money.parse(_monto.text)!,
            fecha: fecha,
            nota: _nota.text.trim().isEmpty ? null : _nota.text.trim(),
          ),
        );
    ref.invalidate(gastosDelMesProvider);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final storeId = ref.watch(currentStoreProvider);
    return Form(
      key: _formKey,
      child: OmniDialog(
        title: 'Anotar gasto',
        icon: LucideIcons.receipt,
        actions: OmniDialogActions(
          onCancel: () => Navigator.pop(context),
          onConfirm: storeId == null ? null : () => _guardar(storeId),
          confirmLabel: 'Guardar',
          loading: _guardando,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: OmniSpacing.sm,
              runSpacing: OmniSpacing.sm,
              children: [
                for (final cat in CategoriaGasto.values)
                  OmniSelectableChip(
                    label: cat.corto,
                    selected: cat == _categoria,
                    onTap: () => setState(() => _categoria = cat),
                  ),
              ],
            ),
            const SizedBox(height: OmniSpacing.base),
            OmniTextField(
              controller: _monto,
              label: 'Valor',
              prefixIcon: LucideIcons.dollarSign,
              autofocus: true,
              tabularDigits: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              validator: (v) => (Money.parse(v) ?? 0) <= 0
                  ? 'Escribe un valor mayor a cero'
                  : null,
            ),
            const SizedBox(height: OmniSpacing.sm),
            OmniTextField(controller: _nota, label: 'Nota (opcional)'),
          ],
        ),
      ),
    );
  }
}
