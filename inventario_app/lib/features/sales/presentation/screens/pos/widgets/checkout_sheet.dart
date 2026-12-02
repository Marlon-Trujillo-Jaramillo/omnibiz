import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:inventario_app/app/router/app_routes.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';
import 'package:inventario_app/shared/providers/receipt_after_sale_provider.dart';
import 'package:inventario_app/shared/providers/breb_qr_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/error/error_mapper.dart';
import 'package:inventario_app/core/utils/app_currency.dart';
import 'package:inventario_app/core/utils/app_result.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/customers/presentation/providers/customers_notifier.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/features/sales/presentation/providers/cart_notifier.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/invoicing/presentation/providers/invoicing_providers.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';
import 'package:inventario_app/core/receipt_service.dart';
import 'package:inventario_app/shared/providers/currency_provider.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'customer_selector.dart';
import 'sale_celebration.dart';

final _paymentMethodProvider = StateProvider.autoDispose<String>(
  (ref) => PaymentMethods.cash,
);

class CheckoutSheet extends ConsumerWidget {
  const CheckoutSheet({super.key, required this.businessContext});
  final String businessContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(cartProvider);
    final method = ref.watch(_paymentMethodProvider);
    final selectedCustId = session.selectedCustomerId;
    final customers = ref.watch(customersProvider).valueOrNull ?? [];
    final customer = selectedCustId != null
        ? customers.where((c) => c.id == selectedCustId).firstOrNull
        : null;
    final total = session.total;
    // El cupo de fiado se valida antes de confirmar (y otra vez en la
    // transacción): pasarse no deja confirmar.
    final overLimit =
        customer != null &&
        method == PaymentMethods.credit &&
        customer.exceedsCredit(total);

    // Fiado sin cliente no es válido: si se quita el cliente, volver a Efectivo.
    ref.listen(cartProvider.select((s) => s.selectedCustomerId), (_, next) {
      if (next == null &&
          ref.read(_paymentMethodProvider) == PaymentMethods.credit) {
        ref.read(_paymentMethodProvider.notifier).state = PaymentMethods.cash;
      }
    });

    return OmniSheetBody(
      title: 'Cobrar',
      // Fijo al pie: con el QR de Bre-B el contenido no cabe en un teléfono
      // y el botón quedaba fuera de la pantalla.
      footer: _ConfirmButton(
        total: total,
        // Defensa extra: nunca enviar Fiado si el cliente ya no está.
        method: customer == null && method == PaymentMethods.credit
            ? PaymentMethods.cash
            : method,
        businessContext: businessContext,
        blocked: overLimit,
      ),
      subtitle:
          '${session.itemCount} artículo${session.itemCount == 1 ? '' : 's'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TotalHero(total: total),
          const SizedBox(height: OmniSpacing.xl),
          Text('CLIENTE', style: context.text.overline),
          const SizedBox(height: OmniSpacing.sm),
          const CustomerSelector(),
          const SizedBox(height: OmniSpacing.xl),
          Text('MÉTODO DE PAGO', style: context.text.overline),
          const SizedBox(height: OmniSpacing.sm),
          _PaymentMethodSelector(
            selected: method,
            creditEnabled: customer != null,
          ),
          if (customer == null) ...[
            const SizedBox(height: OmniSpacing.sm),
            Text(
              'Para vender fiado, selecciona un cliente.',
              style: context.text.caption,
            ),
          ],
          AnimatedSize(
            duration: OmniMotion.base,
            curve: OmniMotion.standard,
            child: customer != null && method == PaymentMethods.credit
                ? Padding(
                    padding: const EdgeInsets.only(top: OmniSpacing.md),
                    child: overLimit
                        ? _CupoExcedido(customer: customer)
                        : _FiadoWarning(
                            customerName: customer.name,
                            total: total,
                          ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          AnimatedSize(
            duration: OmniMotion.base,
            curve: OmniMotion.standard,
            child: method == PaymentMethods.breb
                ? Padding(
                    padding: const EdgeInsets.only(top: OmniSpacing.md),
                    child: _BrebPanel(total: total),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────

class _TotalHero extends ConsumerWidget {
  const _TotalHero({required this.total});
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: OmniSpacing.xl,
        vertical: OmniSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: c.primaryBg,
        borderRadius: OmniRadius.xlAll,
        border: Border.all(color: c.primary.withAlpha(60)),
      ),
      child: Column(
        children: [
          Text(
            'Total a cobrar',
            style: context.text.label.copyWith(color: c.primaryText),
          ),
          const SizedBox(height: OmniSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(ref.formatMoney(total), style: context.text.priceHero),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodSelector extends ConsumerWidget {
  const _PaymentMethodSelector({
    required this.selected,
    required this.creditEnabled,
  });
  final String selected;
  final bool creditEnabled;

  static IconData _icon(String m) => switch (m) {
    PaymentMethods.card => LucideIcons.creditCard,
    PaymentMethods.breb => LucideIcons.qrCode,
    PaymentMethods.credit => LucideIcons.notebookPen,
    _ => LucideIcons.banknote,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void select(String m) =>
        ref.read(_paymentMethodProvider.notifier).state = m;

    // Con fuente grande cuatro segmentos en fila no caben: cuadrícula 2×2.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    if (scale > OmniTypography.largeTextScale) {
      final methods = PaymentMethods.all;
      Widget tile(String m) => Expanded(
        child: _PaymentTile(
          method: m,
          icon: _icon(m),
          selected: m == selected,
          enabled: m != PaymentMethods.credit || creditEnabled,
          onTap: () => select(m),
        ),
      );
      return Column(
        key: const Key('payment-grid'),
        children: [
          for (var i = 0; i < methods.length; i += 2) ...[
            if (i > 0) const SizedBox(height: OmniSpacing.sm),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile(methods[i]),
                  const SizedBox(width: OmniSpacing.sm),
                  if (i + 1 < methods.length)
                    tile(methods[i + 1])
                  else
                    const Spacer(),
                ],
              ),
            ),
          ],
        ],
      );
    }

    // Cuatro métodos no caben con ícono y texto en un teléfono: por debajo de
    // ~110 px por botón se muestra solo el texto, que nunca se parte.
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth / PaymentMethods.all.length < 110;
        return SegmentedButton<String>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(
              Size(OmniSizes.controlLg, OmniSizes.controlLg),
            ),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: OmniSpacing.xs),
            ),
          ),
          segments: [
            for (final m in PaymentMethods.all)
              ButtonSegment(
                value: m,
                label: Text(m, maxLines: 1, softWrap: false),
                icon: narrow ? null : Icon(_icon(m), size: OmniSizes.iconMd),
                enabled: m != PaymentMethods.credit || creditEnabled,
              ),
          ],
          selected: {selected},
          onSelectionChanged: (s) => select(s.first),
        );
      },
    );
  }
}

/// Opción de pago de la cuadrícula (fuente grande): el texto puede ocupar
/// varias líneas y el alto crece con él.
class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.method,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });
  final String method;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = !enabled
        ? c.textDisabled
        : selected
        ? c.onPrimary
        : c.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: method,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: Material(
        color: selected ? c.primary : c.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: OmniRadius.mdAll,
          side: BorderSide(color: selected ? c.primaryText : c.borderWeak),
        ),
        child: InkWell(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onTap();
                }
              : null,
          borderRadius: OmniRadius.mdAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: OmniSizes.controlLg),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: OmniSpacing.md,
                vertical: OmniSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: OmniSizes.iconMd, color: fg),
                  const SizedBox(width: OmniSpacing.sm),
                  Flexible(
                    child: Text(
                      method,
                      textAlign: TextAlign.center,
                      style: context.text.bodyMd.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FiadoWarning extends ConsumerWidget {
  const _FiadoWarning({required this.customerName, required this.total});
  final String customerName;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OmniBanner(
      tone: OmniTone.warning,
      icon: LucideIcons.notebookPen,
      title: 'Venta fiada',
      message:
          'Se sumará ${ref.formatMoney(total)} '
          'a la deuda de $customerName.',
    );
  }
}

class _CupoExcedido extends ConsumerWidget {
  const _CupoExcedido({required this.customer});
  final CustomerEntity customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final disponible = customer.creditAvailable ?? 0;
    return OmniBanner(
      tone: OmniTone.danger,
      icon: LucideIcons.gauge,
      title: 'Supera el cupo de fiado',
      message: disponible == 0
          ? '${customer.name} ya usó todo su cupo de '
                '${ref.formatMoney(customer.creditLimit!)}. Cobra en efectivo, '
                'tarjeta o Bre-B, o pídele un abono.'
          : 'A ${customer.name} solo le puedes fiar '
                '${ref.formatMoney(disponible)} más '
                '(cupo de ${ref.formatMoney(customer.creditLimit!)}).',
    );
  }
}

// ── Confirm button ─────────────────────────────────────────────────────────────
class _ConfirmButton extends ConsumerStatefulWidget {
  const _ConfirmButton({
    required this.total,
    required this.method,
    required this.businessContext,
    this.blocked = false,
  });
  final bool blocked;
  final int total;
  final String method;
  final String businessContext;

  @override
  ConsumerState<_ConfirmButton> createState() => _ConfirmButtonState();
}

class _ConfirmButtonState extends ConsumerState<_ConfirmButton> {
  bool _loading = false;

  Future<void> _confirm(int storeId) async {
    setState(() => _loading = true);
    try {
      final session = ref.read(cartProvider);
      final cartNotifier = ref.read(cartProvider.notifier);
      final sale = _buildSale(session, storeId);
      final result = await ref.read(processSaleUseCaseProvider).execute(sale);

      result.when(
        onSuccess: (completedSale) =>
            _handleSuccess(cartNotifier, completedSale),
        onFailure: (failure) => _handleFailure(ErrorMapper.toMessage(failure)),
      );
    } catch (e) {
      _handleFailure('Error inesperado. Intenta de nuevo.');
    }
  }

  SaleEntity _buildSale(PosSessionState session, int storeId) {
    return SaleEntity(
      id: 0,
      items: session.items
          .map(
            (i) => SaleItemEntity(
              productId: i.productId,
              productName: i.productName,
              quantity: i.quantity,
              unitPrice: i.unitPrice,
              totalPrice: i.totalPrice,
              selectedVariants: i.selectedVariants,
            ),
          )
          .toList(),
      totalAmount: widget.total,
      taxAmount: 0,
      discountAmount: 0,
      paymentMethod: widget.method,
      businessContext: widget.businessContext,
      createdAt: DateTime.now(),
      storeId: storeId,
      currencyCode: ref.read(currencyProvider).code,
      customerId: session.selectedCustomerId,
    );
  }

  void _handleFailure(String message) {
    if (!mounted) return;
    setState(() => _loading = false);
    ScaffoldMessenger.of(context).showOmni(message, tone: OmniTone.danger);
  }

  Future<void> _handleSuccess(
    CartNotifier cartNotifier,
    SaleEntity sale,
  ) async {
    // Invalidate caches and close the UI before showing the receipt dialog.
    // The sale is already saved — receipt is best-effort and must not block recovery.
    ref.invalidate(salesInRangeProvider);
    ref.invalidate(salesHistoryProvider);
    ref.invalidate(customersProvider);
    ref.invalidate(productsProvider);
    cartNotifier.clear();
    // Documento POS electrónico (solo si la sucursal lo activó): se reserva el
    // número en local y se envía en segundo plano; sin internet queda en cola.
    facturarVentaEnSegundoPlano(
      ref,
      storeId: sale.storeId,
      saleId: sale.id,
      total: sale.totalAmount,
    ).ignore();
    if (mounted) {
      final amount = ref.formatSaleMoney(sale.totalAmount, sale.currencyCode);
      // El overlay raíz sobrevive al cierre de los modales.
      SaleCelebration.show(context, saleId: sale.id, amount: amount);
      // Cierra sólo los modales (sheet de cobro y, en móvil, el del carrito):
      // el cajero sigue en el POS para la siguiente venta.
      Navigator.of(context).popUntil((r) => r is! PopupRoute);
    }

    // El recibo siempre se guarda. Abrir la hoja de imprimir/compartir es
    // opcional (Ajustes): en cada venta interrumpe al cajero, y se espera a
    // que termine la celebración para no taparla.
    if (ref.read(receiptAfterSaleProvider)) {
      Future<void>.delayed(
        SaleCelebration.duration,
        () => ReceiptService.generateAndSaveReceipt(sale),
      ).ignore();
    } else {
      ReceiptService.saveReceipt(sale).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sin sucursal cargada no se puede vender (nunca se escribe storeId 0).
    final storeId = ref.watch(currentStoreProvider);
    // Bre-B sin llave configurada: no hay a dónde transferir.
    final brebMissing =
        widget.method == PaymentMethods.breb &&
        ref.watch(brebKeyProvider) == null;
    return OmniButton(
      label: 'Confirmar venta',
      variant: OmniButtonVariant.accent,
      onPressed: _loading || storeId == null || brebMissing || widget.blocked
          ? null
          : () => _confirm(storeId),
      loading: _loading,
      fullWidth: true,
      size: OmniButtonSize.xl,
      icon: LucideIcons.checkCircle2,
    );
  }
}

// ── Bre-B ─────────────────────────────────────────────────────────────────────

/// Datos para que el cliente pague por Bre-B desde su banco: la llave del
/// negocio y el monto exacto, cada uno con su botón de copiar. La app no
/// verifica el pago: el cajero confirma la venta cuando lo ve en su cuenta.
class _BrebPanel extends ConsumerWidget {
  const _BrebPanel({required this.total});
  final int total;

  /// Monto sin símbolo ni separadores, como lo piden las apps de banco.
  static String _plainAmount(int cents) =>
      cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final key = ref.watch(brebKeyProvider);
    if (key == null) {
      return OmniBanner(
        tone: OmniTone.warning,
        icon: LucideIcons.qrCode,
        title: 'Falta tu llave Bre-B',
        message:
            'Configúrala en Ajustes para cobrar por transferencia inmediata.',
        trailing: TextButton(
          onPressed: () =>
              context.push('${AppRoutes.dashboardBase}/${AppRoutes.settings}'),
          child: const Text('Configurar'),
        ),
      );
    }
    final type = BrebKey.typeOf(key);
    final qr = ref.watch(brebQrProvider);
    return Container(
      key: const Key('breb-panel'),
      padding: const EdgeInsets.all(OmniSpacing.base),
      decoration: BoxDecoration(
        color: c.bgRaised,
        borderRadius: OmniRadius.lgAll,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (qr != null) ...[
            Center(
              child: ClipRRect(
                borderRadius: OmniRadius.mdAll,
                child: Image.memory(
                  qr,
                  key: const Key('breb-qr'),
                  width: OmniSizes.qrCode,
                  height: OmniSizes.qrCode,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: 'Código QR de cobro Bre-B',
                ),
              ),
            ),
            const SizedBox(height: OmniSpacing.md),
          ],
          Text(
            qr == null
                ? 'El cliente transfiere desde su banco a tu llave:'
                : 'El cliente escanea el QR o transfiere a tu llave:',
            style: context.text.bodySm,
          ),
          const SizedBox(height: OmniSpacing.md),
          _CopyRow(
            label: 'Llave${type == null ? '' : ' · ${type.label}'}',
            value: key,
            copyValue: key,
          ),
          const Divider(height: OmniSpacing.xl),
          _CopyRow(
            label: 'Monto exacto',
            value: ref.formatMoney(total),
            copyValue: _plainAmount(total),
          ),
          const SizedBox(height: OmniSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.info,
                size: OmniSizes.iconSm,
                color: c.textMuted,
              ),
              const SizedBox(width: OmniSpacing.sm),
              Expanded(
                child: Text(
                  'Confirma la venta cuando veas el pago en tu cuenta.',
                  style: context.text.caption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CopyRow extends StatefulWidget {
  const _CopyRow({
    required this.label,
    required this.value,
    required this.copyValue,
  });
  final String label;
  final String value;
  final String copyValue;

  @override
  State<_CopyRow> createState() => _CopyRowState();
}

class _CopyRowState extends State<_CopyRow> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.copyValue));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.label, style: context.text.caption),
              const SizedBox(height: OmniSpacing.xxs),
              SelectableText(widget.value, style: context.text.moneyMd),
            ],
          ),
        ),
        OmniButton(
          label: _copied ? 'Copiado' : 'Copiar',
          icon: _copied ? LucideIcons.check : LucideIcons.copy,
          variant: OmniButtonVariant.secondary,
          size: OmniButtonSize.sm,
          onPressed: _copy,
        ),
      ],
    );
  }
}
