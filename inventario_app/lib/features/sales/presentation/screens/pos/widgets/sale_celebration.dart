import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

/// Celebración "¡Vendido!" al registrar una venta. Reemplaza al snackbar.
///
/// No bloquea: va en el overlay raíz dentro de un [IgnorePointer], así el
/// cajero puede empezar la siguiente venta mientras se ve. Dura
/// [SaleCelebration.duration] y se quita sola.
///
/// Secuencia (con movimiento):
/// 1. el sello menta entra con resorte y se expande un anillo;
/// 2. el check se dibuja trazo a trazo;
/// 3. estalla confeti pastel con gravedad y giro;
/// 4. todo se desvanece.
///
/// Con "reducir movimiento" (Apple HIG 5.4) no hay escala, anillo ni confeti:
/// el check aparece completo y la tarjeta sólo entra y sale con opacidad.
/// Vibración de éxito (HIG 8.7) y anuncio para lectores de pantalla.
abstract final class SaleCelebration {
  static const Duration duration = Duration(milliseconds: 1800);

  /// Muestra la celebración sobre todo (incluidos los modales que se cierran).
  static void show(
    BuildContext context, {
    required int saleId,
    required String amount,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _successHaptic();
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

  /// Patrón de "éxito" al estilo de iOS: golpe medio y uno leve justo después.
  static void _successHaptic() {
    HapticFeedback.mediumImpact();
    Future<void>.delayed(
      const Duration(milliseconds: 110),
      HapticFeedback.lightImpact,
    );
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

  // Fases sobre la duración total (1.8 s).
  late final Animation<double> _pop = _phase(0, 0.32, OmniMotion.emphasized);
  late final Animation<double> _ring = _phase(0.04, 0.55, OmniMotion.standard);
  late final Animation<double> _check = _phase(0.16, 0.42, Curves.easeOutCubic);
  late final Animation<double> _fadeIn = _phase(0, 0.1, Curves.easeOut);
  late final Animation<double> _fadeOut = _phase(0.82, 1, Curves.easeIn);

  /// Confeti: arranca cuando el check está a medio dibujar.
  static const double _confettiStart = 0.22;

  late final List<_Particle> _particles = _Particle.burst(
    seed: widget.saleId,
    count: 42,
  );

  Animation<double> _phase(double begin, double end, Curve curve) =>
      CurvedAnimation(
        parent: _controller,
        curve: Interval(begin, end, curve: curve),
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
    // Lienzo del confeti: más grande que la tarjeta para que las piezas
    // salgan por los lados. El origen es el centro del sello.
    const stage = Size(seal * 5, seal * 6);
    // Centro del sello: la tarjeta va centrada y el sello está en su parte
    // superior, ~0.65 sellos por encima del centro del escenario.
    final sealOrigin = Offset(stage.width / 2, stage.height / 2 - seal * 0.65);

    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: SizedBox.fromSize(
            size: stage,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final opacity = (_fadeIn.value * (1 - _fadeOut.value)).clamp(
                  0.0,
                  1.0,
                );
                return Opacity(
                  opacity: opacity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      child!,
                      if (!reduceMotion)
                        Positioned.fill(
                          child: CustomPaint(
                            key: const Key('sale-confetti'),
                            painter: _ConfettiPainter(
                              particles: _particles,
                              colors: c.confetti,
                              origin: sealOrigin,
                              progress: _controller.value,
                              start: _confettiStart,
                              totalSeconds:
                                  SaleCelebration.duration.inMilliseconds /
                                  1000,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
              child: AnimatedBuilder(
                animation: _pop,
                builder: (context, child) => Transform.scale(
                  scale: reduceMotion ? 1.0 : 0.6 + 0.4 * _pop.value,
                  child: child,
                ),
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
                              child: AnimatedBuilder(
                                animation: _check,
                                builder: (context, _) => CustomPaint(
                                  painter: _CheckPainter(
                                    progress: reduceMotion ? 1 : _check.value,
                                    color: c.onBrandAccent,
                                  ),
                                ),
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
                      Text(
                        'Venta #${widget.saleId}',
                        style: context.text.caption,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Check que se dibuja de izquierda a derecha según [progress] (0–1).
class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.72, size.height * 0.37);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (sum, m) => sum + m.length);
    var remaining = total * progress.clamp(0.0, 1.0);
    for (final PathMetric m in metrics) {
      if (remaining <= 0) break;
      canvas.drawPath(m.extractPath(0, math.min(remaining, m.length)), paint);
      remaining -= m.length;
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// Pieza de confeti con su trayectoria balística fija (semilla = id de venta).
class _Particle {
  const _Particle({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.colorIndex,
    required this.isCircle,
  });

  final double angle; // radianes; 0 = derecha, -π/2 = arriba
  final double speed; // px/s
  final double spin; // vueltas/s
  final double size; // px
  final int colorIndex;
  final bool isCircle;

  static List<_Particle> burst({required int seed, required int count}) {
    final rnd = math.Random(seed);
    return List.generate(count, (i) {
      // Abanico hacia arriba (±80° respecto a la vertical) para que caigan
      // alrededor de la tarjeta en vez de tapar el monto.
      final spread = (rnd.nextDouble() * 2 - 1) * (math.pi * 0.62);
      return _Particle(
        angle: -math.pi / 2 + spread,
        speed: 520 + rnd.nextDouble() * 420,
        spin: (rnd.nextDouble() * 2 - 1) * 2.2,
        size: 7 + rnd.nextDouble() * 6,
        colorIndex: i,
        isCircle: rnd.nextDouble() < 0.35,
      );
    });
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.particles,
    required this.colors,
    required this.origin,
    required this.progress,
    required this.start,
    required this.totalSeconds,
  });

  final List<_Particle> particles;
  final List<Color> colors;
  final Offset origin;
  final double progress;
  final double start;
  final double totalSeconds;

  static const double _gravity = 900; // px/s²
  static const double _drag = 0.18; // frenado del aire (factor por segundo)

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= start) return;
    final local = (progress - start) / (1 - start); // 0–1 dentro del confeti
    final t = local * totalSeconds * (1 - start); // segundos desde el estallido
    final fade = local < 0.6 ? 1.0 : (1 - (local - 0.6) / 0.4).clamp(0.0, 1.0);
    final dragFactor = math.pow(_drag, t).toDouble();
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final v = p.speed * dragFactor;
      final dx = math.cos(p.angle) * v * t;
      final dy = math.sin(p.angle) * v * t + 0.5 * _gravity * t * t * 0.55;
      final pos = origin + Offset(dx, dy);
      paint.color = colors[p.colorIndex % colors.length].withValues(
        alpha: fade,
      );
      canvas
        ..save()
        ..translate(pos.dx, pos.dy)
        ..rotate(p.spin * t * 2 * math.pi);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}
