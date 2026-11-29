import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/inventory/domain/suggested_order.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/features/stores/presentation/providers/stores_notifier.dart';
import 'package:inventario_app/shared/providers/currency_provider.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

/// Pedido sugerido al proveedor según lo vendido en las últimas 4 semanas.
class SuggestedOrderSheet extends ConsumerWidget {
  const SuggestedOrderSheet({super.key});

  static Future<void> show(BuildContext context) =>
      showOmniSheet<void>(context, builder: (_) => const SuggestedOrderSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final sales = ref.watch(
      salesInRangeProvider(lastDaysRange(SuggestedOrder.windowDays)),
    );

    return OmniSheetBody(
      title: 'Pedido sugerido',
      subtitle:
          'Para ${SuggestedOrder.coverDays} días, según lo vendido en las '
          'últimas ${SuggestedOrder.windowDays ~/ 7} semanas',
      child: switch ((products, sales)) {
        (AsyncData(value: final p), AsyncData(value: final s)) => _Body(
          lines: SuggestedOrder.compute(products: p, sales: s),
        ),
        (AsyncError(), _) || (_, AsyncError()) => const OmniErrorState(
          message: 'No se pudo calcular el pedido.',
        ),
        _ => const OmniSkeletonList(count: 4),
      },
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.lines});
  final List<SuggestedOrderLine> lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lines.isEmpty) {
      return const OmniEmptyState(
        icon: LucideIcons.packageCheck,
        title: 'No hace falta pedir nada',
        compact: true,
        subtitle:
            'Con lo que vendes, tu stock alcanza para las próximas semanas.',
      );
    }
    final total = lines.fold<int>(0, (sum, l) => sum + l.estimatedCost);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OmniCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, l) in lines.indexed) ...[
                if (i > 0) const Divider(indent: OmniSpacing.base),
                _LineRow(line: l),
              ],
            ],
          ),
        ),
        const SizedBox(height: OmniSpacing.base),
        Row(
          children: [
            Expanded(child: Text('Costo estimado', style: context.text.bodySm)),
            Text(ref.formatMoney(total), style: context.text.moneyMd),
          ],
        ),
        const SizedBox(height: OmniSpacing.lg),
        OmniButton(
          label: 'Enviar al proveedor',
          icon: LucideIcons.send,
          fullWidth: true,
          size: OmniButtonSize.lg,
          onPressed: () => _share(ref),
        ),
      ],
    );
  }

  Future<void> _share(WidgetRef ref) async {
    HapticFeedback.mediumImpact();
    final storeId = ref.read(currentStoreProvider);
    final storeName = ref
        .read(storesProvider)
        .valueOrNull
        ?.where((s) => s.id == storeId)
        .firstOrNull
        ?.name;
    await SharePlus.instance.share(
      ShareParams(
        text: SuggestedOrder.message(lines, storeName: storeName),
        subject: 'Pedido',
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});
  final SuggestedOrderLine line;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = line.product;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: OmniSpacing.base,
        vertical: OmniSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  style: context.text.bodyMd,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: OmniSpacing.xxs),
                Text(
                  'Quedan ${p.stock < 0 ? 0 : p.stock} · vendiste '
                  '${line.soldInWindow}',
                  style: context.text.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: OmniSpacing.md),
          Semantics(
            label: 'Pedir ${line.quantity}',
            excludeSemantics: true,
            child: Text(
              '+${line.quantity}',
              style: context.text.headingSm.tabular.copyWith(
                color: c.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
