import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/omni_theme_extensions.dart';
import '../../tokens/omni_colors.dart';
import '../../tokens/omni_sizes.dart';
import '../../tokens/omni_spacing.dart';
import '../atoms/omni_button.dart';

/// Ícono en doble halo tintado: base visual de estados vacíos y de error.
///
/// Con [entrance] (0–1) el ícono entra con resorte y aparecen puntos pastel
/// alrededor; sin él (por defecto) se dibuja en su estado final.
class OmniStateIllustration extends StatelessWidget {
  const OmniStateIllustration({
    super.key,
    required this.icon,
    this.tone = OmniTone.brand,
    this.compact = false,
    this.entrance,
  });

  final IconData icon;
  final OmniTone tone;
  final bool compact;

  /// Progreso de la animación de entrada; `null` = estado final, sin adornos.
  final Animation<double>? entrance;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = c.toneFg(tone);
    final outer = compact
        ? OmniSizes.avatarXl
        : OmniSizes.avatarXl + OmniSpacing.xxl;
    final inner = compact
        ? OmniSizes.avatarLg - OmniSpacing.xs
        : OmniSizes.avatarXl;
    final decorated = entrance != null && tone == OmniTone.brand;

    Widget halo() => Container(
      width: outer,
      height: outer,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: decorated
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  c.primary.withAlpha(c.isDark ? 50 : 90),
                  c.brandAccent.withAlpha(c.isDark ? 40 : 80),
                ],
              )
            : null,
        color: decorated ? null : fg.withAlpha(c.isDark ? 14 : 10),
      ),
    );

    Widget core() => Container(
      width: inner,
      height: inner,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: decorated ? c.bgSurface : c.toneBg(tone),
        border: Border.all(color: fg.withAlpha(40)),
        boxShadow: decorated ? c.cardShadow : null,
      ),
      child: Icon(
        icon,
        size: compact ? OmniSizes.iconLg : OmniSizes.iconXl,
        color: fg,
      ),
    );

    final anim = entrance;
    if (anim == null) {
      return SizedBox.square(
        dimension: outer,
        child: Stack(alignment: Alignment.center, children: [halo(), core()]),
      );
    }

    // Fases dentro de la entrada: halo 0–45 %, ícono 10–60 % (resorte),
    // puntos 35–100 % escalonados.
    final haloT = CurvedAnimation(
      parent: anim,
      curve: const Interval(0, 0.45, curve: OmniMotion.standard),
    );
    final coreT = CurvedAnimation(
      parent: anim,
      curve: const Interval(0.1, 0.6, curve: OmniMotion.emphasized),
    );
    final colors = c.confetti;
    final dotSize = compact ? OmniSpacing.xs : OmniSpacing.sm;

    return SizedBox.square(
      dimension: outer + dotSize * 2,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Transform.scale(
              scale: 0.7 + 0.3 * haloT.value,
              child: Opacity(opacity: haloT.value, child: halo()),
            ),
            Transform.scale(scale: coreT.value.clamp(0.0, 1.2), child: core()),
            if (decorated)
              for (var i = 0; i < _dotAngles.length; i++)
                _Dot(
                  progress: CurvedAnimation(
                    parent: anim,
                    curve: Interval(
                      0.35 + i * 0.1,
                      math.min(1, 0.65 + i * 0.1),
                      curve: OmniMotion.emphasized,
                    ),
                  ).value,
                  angle: _dotAngles[i],
                  radius: outer / 2 + dotSize * 0.2,
                  size: dotSize * (i.isEven ? 1 : 0.7),
                  color: colors[i % colors.length],
                ),
          ],
        ),
      ),
    );
  }

  /// Posiciones fijas (radianes) de los puntos alrededor del halo.
  static const _dotAngles = [-2.3, -0.6, 0.35, 1.9, 2.75];
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.progress,
    required this.angle,
    required this.radius,
    required this.size,
    required this.color,
  });

  final double progress;
  final double angle;
  final double radius;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.2);
    // Sale desde el borde del halo hacia su posición final.
    final r = radius * (0.85 + 0.15 * p.clamp(0.0, 1.0));
    return Transform.translate(
      offset: Offset(math.cos(angle) * r, math.sin(angle) * r),
      child: Transform.scale(
        scale: p,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// Estado vacío del sistema de diseño.
///
/// Entra con una sola animación escalonada (ilustración con resorte y puntos
/// pastel, luego título, texto y acción) y se queda quieto: nada en bucle.
/// Con "reducir movimiento" se muestra directamente en su estado final.
class OmniEmptyState extends StatefulWidget {
  const OmniEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// Versión reducida para paneles (carrito, secciones del dashboard).
  final bool compact;

  @override
  State<OmniEmptyState> createState() => _OmniEmptyStateState();
}

class _OmniEmptyStateState extends State<OmniEmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: OmniMotion.entrance,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  /// Texto/acción que sube y aparece a partir de [begin] (fracción 0–1).
  Widget _rise(double begin, Widget child) {
    final t = CurvedAnimation(
      parent: _entrance,
      curve: Interval(begin, math.min(1, begin + 0.45), curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: t,
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(
          offset: Offset(0, OmniSpacing.md * (1 - t.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? OmniSpacing.lg : OmniSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OmniStateIllustration(
                icon: widget.icon,
                compact: compact,
                entrance: _entrance,
              ),
              SizedBox(height: compact ? OmniSpacing.md : OmniSpacing.lg),
              _rise(
                0.25,
                Text(
                  widget.title,
                  style: compact
                      ? context.text.headingSm
                      : context.text.headingMd,
                  textAlign: TextAlign.center,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: OmniSpacing.sm),
                _rise(
                  0.35,
                  Text(
                    widget.subtitle!,
                    style: context.text.bodySm,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              if (widget.actionLabel != null && widget.onAction != null) ...[
                const SizedBox(height: OmniSpacing.xl),
                _rise(
                  0.45,
                  OmniButton(
                    label: widget.actionLabel!,
                    icon: widget.actionIcon,
                    onPressed: widget.onAction,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
