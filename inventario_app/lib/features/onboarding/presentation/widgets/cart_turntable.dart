import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

/// Carrito 3D del onboarding como giro pregrabado (ver `assets/3d/README.md`).
///
/// Son [frameCount] cuadros renderizados alrededor del modelo: no usa motor 3D,
/// WebView ni red, así que va fluido en teléfonos de gama baja y la app sigue
/// siendo 100 % offline.
///
/// - Gira solo, una vuelta cada [period].
/// - Se arrastra con el dedo (vibración leve al soltar); al soltar sigue girando.
/// - Con "reducir movimiento" no gira solo; arrastrarlo sigue funcionando.
class CartTurntable extends StatefulWidget {
  const CartTurntable({
    super.key,
    this.size = OmniSizes.avatarXl * 3,
    this.period = const Duration(seconds: 7),
  });

  final double size;
  final Duration period;

  static const int frameCount = 48;

  static String frameAsset(int i) =>
      'assets/3d/cart/cart_${i.toString().padLeft(2, '0')}.webp';

  @override
  State<CartTurntable> createState() => CartTurntableState();
}

@visibleForTesting
class CartTurntableState extends State<CartTurntable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  /// Giro acumulado por arrastre, en vueltas.
  double _dragTurns = 0;
  bool _precached = false;
  bool _reduceMotion = false;

  /// Cuadro visible ahora (expuesto para tests).
  int get frame {
    final turns = _spin.value + _dragTurns;
    final i = (turns * CartTurntable.frameCount).floor();
    return i % CartTurntable.frameCount;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncSpin();
    if (!_precached) {
      _precached = true;
      for (var i = 0; i < CartTurntable.frameCount; i++) {
        precacheImage(AssetImage(CartTurntable.frameAsset(i)), context);
      }
    }
  }

  void _syncSpin() {
    if (_reduceMotion) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  void _onDragStart(DragStartDetails _) => _spin.stop();

  void _onDragUpdate(DragUpdateDetails d) {
    // Una vuelta completa al arrastrar ~1.5 veces el ancho del modelo.
    setState(() => _dragTurns -= d.delta.dx / (widget.size * 1.5));
  }

  void _onDragEnd(DragEndDetails _) {
    HapticFeedback.selectionClick();
    _syncSpin();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Carrito de compras en 3D',
      hint: 'Desliza a los lados para girarlo',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: _spin,
            builder: (context, _) => Image.asset(
              CartTurntable.frameAsset(frame),
              key: const Key('cart-turntable-frame'),
              width: widget.size,
              height: widget.size,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

/// Panel de bienvenida con el carrito girando sobre un fondo pastel suave.
class OnboardingHero extends StatelessWidget {
  const OnboardingHero({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const modelSize = OmniSizes.avatarXl * 3;
    return Container(
      height: modelSize + OmniSpacing.xl,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(OmniRadius.xxl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primaryBg, c.brandAccent.withAlpha(c.isDark ? 40 : 70)],
        ),
      ),
      alignment: Alignment.center,
      child: const CartTurntable(size: modelSize),
    );
  }
}
