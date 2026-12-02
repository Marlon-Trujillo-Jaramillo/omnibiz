import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:inventario_app/app/router/app_routes.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/utils/app_currency.dart';
import 'package:inventario_app/core/utils/currency_formatter.dart';
import 'package:inventario_app/features/invoicing/presentation/widgets/invoicing_section.dart';
import 'package:inventario_app/features/settings/presentation/widgets/backup_section.dart';
import 'package:inventario_app/features/settings/presentation/widgets/demo_section.dart';
import 'package:inventario_app/features/stores/presentation/providers/stores_notifier.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';
import 'package:inventario_app/shared/providers/breb_qr_provider.dart';
import 'package:inventario_app/shared/providers/currency_provider.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:inventario_app/shared/providers/receipt_after_sale_provider.dart';
import 'package:inventario_app/shared/providers/theme_mode_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final themeMode = ref.watch(themeModeProvider);
    final currentId = ref.watch(currentStoreProvider);
    final storesAsync = ref.watch(storesProvider);
    final currentStore = storesAsync.valueOrNull
        ?.where((s) => s.id == currentId)
        .firstOrNull;

    return OmniLargeTitleScaffold(
      title: 'Configuración',
      maxWidth: OmniBreakpoints.tablet + OmniSpacing.xxxl * 2,
      body: OmniResponsiveCenter(
        maxWidth: OmniBreakpoints.tablet + OmniSpacing.xxxl * 2,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            OmniSpacing.base,
            OmniSpacing.sm,
            OmniSpacing.base,
            OmniSpacing.xxl,
          ),
          children: [
            const _SectionHeader('Apariencia'),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Tema', style: context.text.rowTitle),
                  const SizedBox(height: OmniSpacing.xxs),
                  Text(
                    '"Sistema" sigue el modo claro/oscuro del dispositivo.',
                    style: context.text.caption,
                  ),
                  const SizedBox(height: OmniSpacing.md),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Sistema'),
                        icon: Icon(
                          LucideIcons.monitorSmartphone,
                          size: OmniSizes.iconSm,
                        ),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Claro'),
                        icon: Icon(LucideIcons.sun, size: OmniSizes.iconSm),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Oscuro'),
                        icon: Icon(LucideIcons.moon, size: OmniSizes.iconSm),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) {
                      HapticFeedback.selectionClick();
                      ref.read(themeModeProvider.notifier).setMode(s.first);
                    },
                  ),
                ],
              ),
            ),
            const _SectionHeader('Sucursal'),
            _StoresTile(
              storeName: currentStore?.name ?? 'Sin sucursal',
              onTap: () => context.push(
                '${AppRoutes.dashboardBase}/${AppRoutes.stores}',
              ),
            ),
            // El respaldo a archivo (.omnibak) usa almacenamiento local que no
            // existe en el navegador; solo se muestra en la app instalada.
            if (!kIsWeb) ...[
              const _SectionHeader('Respaldo de datos'),
              const BackupSection(),
            ],
            const _SectionHeader('Ventas'),
            const _ReceiptAfterSaleTile(),
            const _SectionHeader('Facturación electrónica (DIAN)'),
            const InvoicingSection(),
            const _SectionHeader('Cobros con Bre-B'),
            const OmniCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _BrebKeyTile(),
                  Divider(indent: OmniSpacing.base),
                  _BrebQrTile(),
                ],
              ),
            ),
            const _SectionHeader('Moneda del sistema'),
            OmniCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, c) in AppCurrency.values.indexed) ...[
                    if (i > 0) const Divider(indent: OmniSpacing.base),
                    _CurrencyTile(
                      currency: c,
                      selected: currency == c,
                      onTap: () =>
                          _changeCurrency(context, ref, from: currency, to: c),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: OmniSpacing.md),
            const OmniBanner(tone: OmniTone.warning, message: _currencyWarning),
            const _SectionHeader('Vista previa'),
            _PreviewCard(currency: currency),
            const DemoSection(),
          ],
        ),
      ),
    );
  }
}

/// Los montos se guardan sin moneda (salvo las ventas): cambiarla NO
/// convierte precios ni deudas, sólo cambia cómo se muestran.
const _currencyWarning =
    'Cambiar la moneda no convierte los montos: precios, costos y deudas '
    'existentes se mostrarán con la nueva moneda sin conversión. Las ventas '
    'ya registradas conservan la moneda con la que se hicieron.';

Future<void> _changeCurrency(
  BuildContext context,
  WidgetRef ref, {
  required AppCurrency from,
  required AppCurrency to,
}) async {
  if (from == to) return;
  final ok = await OmniConfirmDialog.show(
    context,
    title: 'Cambiar moneda a ${to.code}',
    body: _currencyWarning,
    confirmLabel: 'Cambiar',
  );
  if (!ok) return;
  HapticFeedback.selectionClick();
  await ref.read(currencyProvider.notifier).setCurrency(to);
}

// ── Stores tile ────────────────────────────────────────────────────────────────
class _StoresTile extends StatelessWidget {
  const _StoresTile({required this.storeName, required this.onTap});
  final String storeName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OmniCard(
      onTap: onTap,
      child: Row(
        children: [
          const OmniIconAvatar(icon: LucideIcons.store),
          const SizedBox(width: OmniSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sucursal activa', style: context.text.caption),
                const SizedBox(height: OmniSpacing.xxs),
                Text(storeName, style: context.text.rowTitle),
              ],
            ),
          ),
          Icon(
            LucideIcons.chevronRight,
            size: OmniSizes.iconSm,
            color: context.colors.textMuted,
          ),
        ],
      ),
    );
  }
}

// ── Section header ─────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      OmniSpacing.xs,
      OmniSpacing.xl,
      0,
      OmniSpacing.sm,
    ),
    child: Text(title.toUpperCase(), style: context.text.overline),
  );
}

// ── Currency tile ──────────────────────────────────────────────────────────────
class _CurrencyTile extends StatelessWidget {
  const _CurrencyTile({
    required this.currency,
    required this.selected,
    required this.onTap,
  });
  final AppCurrency currency;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(OmniSpacing.base),
        child: Row(
          children: [
            Text(currency.flag, style: context.text.headingLg),
            const SizedBox(width: OmniSpacing.base),
            Expanded(child: Text(currency.label, style: context.text.rowTitle)),
            AnimatedSwitcher(
              duration: OmniMotion.base,
              child: selected
                  ? Icon(
                      LucideIcons.checkCircle2,
                      key: const ValueKey(true),
                      color: c.primaryText,
                      size: OmniSizes.iconMd,
                    )
                  : Icon(
                      LucideIcons.circle,
                      key: const ValueKey(false),
                      color: c.borderWeak,
                      size: OmniSizes.iconMd,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Preview card ───────────────────────────────────────────────────────────────
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.currency});
  final AppCurrency currency;

  @override
  Widget build(BuildContext context) {
    return OmniCard(
      child: Column(
        children: [
          _PreviewRow(
            label: 'Precio pequeño',
            value: CurrencyFormatter.format(999_000, currency),
          ),
          _PreviewRow(
            label: 'Precio mediano',
            value: CurrencyFormatter.format(12_500_000, currency),
          ),
          _PreviewRow(
            label: 'Precio grande',
            value: CurrencyFormatter.format(150_000_000, currency),
          ),
          _PreviewRow(
            label: 'Formato compacto',
            value: CurrencyFormatter.compact(250_000_000, currency),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: OmniSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: context.text.bodySm),
          Text(value, style: context.text.moneySm),
        ],
      ),
    );
  }
}

// ── Bre-B ─────────────────────────────────────────────────────────────────────

/// Llave Bre-B del negocio: con ella el POS muestra a dónde transferir.
class _BrebKeyTile extends ConsumerWidget {
  const _BrebKeyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final key = ref.watch(brebKeyProvider);
    final type = key == null ? null : BrebKey.typeOf(key);
    return InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => _BrebKeyDialog(initial: key),
      ),
      child: Padding(
        padding: const EdgeInsets.all(OmniSpacing.base),
        child: Row(
          children: [
            OmniIconAvatar(
              icon: LucideIcons.qrCode,
              color: c.primaryText,
              background: c.primaryBg,
            ),
            const SizedBox(width: OmniSpacing.base),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Llave Bre-B', style: context.text.rowTitle),
                  const SizedBox(height: OmniSpacing.xxs),
                  Text(
                    key == null
                        ? 'Agrega tu llave para cobrar por transferencia inmediata'
                        : '$key · ${type?.label.toLowerCase() ?? 'llave'}',
                    style: context.text.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (key == null) ...[
              const SizedBox(width: OmniSpacing.sm),
              const OmniTag(label: 'Sin configurar', dense: true),
            ],
            const SizedBox(width: OmniSpacing.sm),
            Icon(
              LucideIcons.chevronRight,
              size: OmniSizes.iconSm,
              color: c.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptAfterSaleTile extends ConsumerWidget {
  const _ReceiptAfterSaleTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final on = ref.watch(receiptAfterSaleProvider);
    return OmniCard(
      padding: EdgeInsets.zero,
      child: SwitchListTile.adaptive(
        value: on,
        onChanged: (v) => ref.read(receiptAfterSaleProvider.notifier).set(v),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: OmniSpacing.base,
          vertical: OmniSpacing.xs,
        ),
        secondary: OmniIconAvatar(
          icon: LucideIcons.receipt,
          color: c.primaryText,
          background: c.primaryBg,
        ),
        title: Text('Abrir el recibo al vender', style: context.text.rowTitle),
        subtitle: Text(
          on
              ? 'Después de cada venta se abre para imprimir o compartir'
              : 'Se guarda solo; imprímelo o compártelo desde el historial',
          style: context.text.caption,
        ),
      ),
    );
  }
}

/// Imagen del QR de cobro que entrega el banco: se muestra al cobrar con
/// Bre-B y en el estado de cuenta del fiado.
class _BrebQrTile extends ConsumerStatefulWidget {
  const _BrebQrTile();

  @override
  ConsumerState<_BrebQrTile> createState() => _BrebQrTileState();
}

class _BrebQrTileState extends ConsumerState<_BrebQrTile> {
  bool _busy = false;

  Future<void> _pick() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );
      final bytes = picked?.files.single.bytes;
      if (bytes == null) return;
      final png = await BrebQrImage.normalize(bytes);
      await ref.read(brebQrProvider.notifier).set(png);
      messenger.showOmni('QR guardado', tone: OmniTone.success);
    } on BrebQrImageException catch (e) {
      messenger.showOmni(e.message, tone: OmniTone.danger);
    } catch (_) {
      messenger.showOmni('No se pudo guardar el QR', tone: OmniTone.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final ok = await OmniConfirmDialog.show(
      context,
      icon: LucideIcons.qrCode,
      title: 'Quitar QR',
      body: 'Al cobrar con Bre-B se mostrará solo la llave.',
      confirmLabel: 'Quitar',
      destructive: true,
    );
    if (ok) await ref.read(brebQrProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final qr = ref.watch(brebQrProvider);
    return InkWell(
      key: const Key('breb-qr-tile'),
      onTap: _busy ? null : _pick,
      child: Padding(
        padding: const EdgeInsets.all(OmniSpacing.base),
        child: Row(
          children: [
            if (qr == null)
              OmniIconAvatar(
                icon: LucideIcons.imagePlus,
                color: c.primaryText,
                background: c.primaryBg,
              )
            else
              ClipRRect(
                borderRadius: OmniRadius.smAll,
                child: Image.memory(
                  qr,
                  width: OmniSizes.avatarMd,
                  height: OmniSizes.avatarMd,
                  fit: BoxFit.cover,
                  semanticLabel: 'Código QR de cobro',
                ),
              ),
            const SizedBox(width: OmniSpacing.base),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    qr == null ? 'QR de tu banco' : 'QR de cobro guardado',
                    style: context.text.rowTitle,
                  ),
                  const SizedBox(height: OmniSpacing.xxs),
                  Text(
                    qr == null
                        ? 'Opcional: el cliente lo escanea en vez de escribir la llave'
                        : 'Toca para cambiarlo',
                    style: context.text.caption,
                  ),
                ],
              ),
            ),
            if (_busy)
              const SizedBox.square(
                dimension: OmniSizes.iconSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (qr != null)
              IconButton(
                tooltip: 'Quitar QR',
                onPressed: _remove,
                icon: Icon(
                  LucideIcons.trash2,
                  size: OmniSizes.iconSm,
                  color: c.danger,
                ),
              )
            else
              Icon(
                LucideIcons.chevronRight,
                size: OmniSizes.iconSm,
                color: c.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}

class _BrebKeyDialog extends ConsumerStatefulWidget {
  const _BrebKeyDialog({required this.initial});
  final String? initial;

  @override
  ConsumerState<_BrebKeyDialog> createState() => _BrebKeyDialogState();
}

class _BrebKeyDialogState extends ConsumerState<_BrebKeyDialog> {
  late final _ctrl = TextEditingController(text: widget.initial ?? '');
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(brebKeyProvider.notifier).set(_ctrl.text);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remove() async {
    await ref.read(brebKeyProvider.notifier).set(null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: OmniDialog(
        title: 'Llave Bre-B',
        icon: LucideIcons.qrCode,
        actions: OmniDialogActions(
          onCancel: () => Navigator.pop(context),
          onConfirm: _save,
          confirmLabel: 'Guardar',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Es la llave con la que recibes transferencias en tu banco: '
              'celular, correo, número de documento o una alfanumérica (@…).',
              style: context.text.bodySm,
            ),
            const SizedBox(height: OmniSpacing.md),
            OmniTextField(
              controller: _ctrl,
              label: 'Tu llave',
              prefixIcon: LucideIcons.keyRound,
              autofocus: true,
              validator: BrebKey.validate,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            if (widget.initial != null) ...[
              const SizedBox(height: OmniSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _remove,
                  child: const Text('Quitar llave'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
