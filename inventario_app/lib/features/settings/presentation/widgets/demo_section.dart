import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:inventario_app/core/demo/demo_seed.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/features/customers/presentation/providers/customers_notifier.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/sales/presentation/providers/cart_notifier.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';

/// Ajustes del demo: restablece los datos de ejemplo. Sólo en `DEMO_MODE`.
class DemoSection extends ConsumerStatefulWidget {
  const DemoSection({super.key, this.enabled = AppConstants.demoMode});

  final bool enabled;

  @override
  ConsumerState<DemoSection> createState() => _DemoSectionState();
}

class _DemoSectionState extends ConsumerState<DemoSection> {
  bool _busy = false;

  Future<void> _reset() async {
    final ok = await OmniConfirmDialog.show(
      context,
      title: 'Restablecer datos de ejemplo',
      body:
          'Se borrarán todos los productos, clientes y ventas actuales y se '
          'volverán a cargar los datos de ejemplo.',
      confirmLabel: 'Restablecer',
      destructive: true,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await DemoSeed.reset(ref.read(databaseProvider));
      await ref.read(brebKeyProvider.notifier).set(DemoSeed.brebKey);
      ref
        ..invalidate(productsProvider)
        ..invalidate(categoriesProvider)
        ..invalidate(customersProvider)
        ..invalidate(salesInRangeProvider)
        ..invalidate(salesHistoryProvider)
        ..invalidate(cartProvider);
      messenger.showOmni(
        'Datos de ejemplo restablecidos',
        tone: OmniTone.success,
      );
    } catch (_) {
      messenger.showOmni(
        'No se pudieron restablecer los datos',
        tone: OmniTone.danger,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            OmniSpacing.xs,
            OmniSpacing.xl,
            0,
            OmniSpacing.sm,
          ),
          child: Text('DEMO', style: context.text.overline),
        ),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Los datos de este demo son inventados. Restablécelos para '
                'volver al estado inicial.',
                style: context.text.caption,
              ),
              const SizedBox(height: OmniSpacing.md),
              OmniButton(
                label: 'Restablecer datos de ejemplo',
                icon: LucideIcons.rotateCcw,
                variant: OmniButtonVariant.secondary,
                loading: _busy,
                onPressed: _busy ? null : _reset,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
