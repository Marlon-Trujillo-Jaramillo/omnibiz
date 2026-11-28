import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

/// Celebración "¡Vendido!" al registrar una venta. Reemplaza al snackbar.
///
/// No bloquea: va en el overlay raíz dentro de un [IgnorePointer], así el
/// cajero puede empezar la siguiente venta mientras se ve. Dura
/// [SaleCelebration.duration] y se quita sola.
///
/// - Pop del sello menta + anillo que se expande + vibración fuerte.
/// - Con "reducir movimiento" activo no hay escala ni anillo: sólo aparece y
///   se desvanece.
/// - Se anuncia a lectores de pantalla.
abstract final class SaleCelebration {
  static const Duration duration = Duration(milliseconds: 1600);

  /// Muestra la celebración sobre todo (incluidos los modales que se cierran).
  static void show(
    BuildContext context, {
    required int saleId,
    required String amount,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    HapticFeedback.heavyImpact();
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Vendido. Venta $saleId por $amount',
      Directionality.of(context),
    ).ignore();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _SaleCelebrationView(
        saleId: saleId,
        amount: amount,
        onDone: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _SaleCelebrationView extends StatefulWidget {
  const _SaleCelebrationView({
    required this.saleId,
    required this.amount,
    required this.onDone,
  });

  final int saleId;
  final String amount;
  final VoidCallback onDone;

  @override
  State<_SaleCelebrationView> createState() => _SaleCelebrationViewState();
}

class _SaleCelebrationViewState extends State<_SaleCelebrationView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SaleCelebration.duration,
  );

  // Entrada (0–35 %): el sello hace pop.
  late final Animation<double> _pop = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.35, curve: OmniMotion.emphasized),
  );

  // Anillo (5–60 %): se expande y se desvanece.
  late final Animation<double> _ring = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.05, 0.6, curve: OmniMotion.standard),
  );

  // Opacidad general: entra rápido (0–12 %) y sale al final (80–100 %).
  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.12, curve: Curves.easeOut),
  );
  late final Animation<double> _fadeOut = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.8, 1, curve: Curves.easeIn),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    const seal = OmniSizes.avatarXl;

    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final opacity = (_fadeIn.value * (1 - _fadeOut.value)).clamp(
                0.0,
                1.0,
              );
              final scale = reduceMotion ? 1.0 : 0.6 + 0.4 * _pop.value;
              return Opacity(
                opacity: opacity,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: Container(
              key: const Key('sale-celebration'),
              padding: const EdgeInsets.symmetric(
                horizontal: OmniSpacing.xl,
                vertical: OmniSpacing.lg,
              ),
              decoration: BoxDecoration(
                color: c.bgModal,
                borderRadius: BorderRadius.circular(OmniRadius.xxl),
                border: Border.all(color: c.borderSubtle),
                boxShadow: c.floatingShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: seal * 1.8,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!reduceMotion)
                          AnimatedBuilder(
                            animation: _ring,
                            builder: (context, _) => Container(
                              width: seal * (1 + 0.8 * _ring.value),
                              height: seal * (1 + 0.8 * _ring.value),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.brandAccent.withValues(
                                    alpha: 1 - _ring.value,
                                  ),
                                  width: OmniSizes.stroke * 2,
                                ),
                              ),
                            ),
                          ),
                        Container(
                          width: seal,
                          height: seal,
                          decoration: BoxDecoration(
                            color: c.brandAccent,
                            shape: BoxShape.circle,
                            boxShadow: c.glow(c.brandAccent),
                          ),
                          child: Icon(
                            LucideIcons.check,
                            size: OmniSizes.iconHero,
                            color: c.onBrandAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: OmniSpacing.sm),
                  Text('¡Vendido!', style: context.text.headingLg),
                  const SizedBox(height: OmniSpacing.xs),
                  Text(widget.amount, style: context.text.priceXl),
                  const SizedBox(height: OmniSpacing.xxs),
                  Text('Venta #${widget.saleId}', style: context.text.caption),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
