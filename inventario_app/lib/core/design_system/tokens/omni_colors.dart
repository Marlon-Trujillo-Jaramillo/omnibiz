import 'package:flutter/material.dart';

/// Paleta de OmniBiz, única fuente de colores de la app.
///
/// Es un [ThemeExtension] con una instancia clara y otra oscura con la misma
/// identidad (lavanda pastel con acento menta sobre grafito lavanda / blanco lavanda). Se lee con
/// `context.colors` (ver `omni_theme_extensions.dart`), así cada pantalla
/// sigue al tema activo sin referenciar colores estáticos.
///
/// Contraste (WCAG 2.1) verificado en ambas variantes:
/// - texto primario/secundario ≥ 7:1 sobre superficies, `textMuted` ≥ 4.5:1;
/// - semánticos (`success`, `warning`, `danger`, `info`, `primaryText`) ≥ 4.5:1
///   sobre su tinte `*Bg` y sobre `bgSurface`;
/// - `onPrimary` (tinta lavanda) sobre `primary` ≥ 7.8:1 y sobre `brandEnd` ≥ 8.8:1;
/// - `onBrandAccent` sobre `brandAccent` (menta) 7.7:1; `onDanger` sobre `dangerFill` 4.8:1;
/// - `primary` es un pastel de relleno: los trazos finos (foco, cursor,
///   progreso, líneas) usan `primaryText`, que cumple 3:1 como componente.
@immutable
class OmniPalette extends ThemeExtension<OmniPalette> {
  const OmniPalette({
    required this.brightness,
    required this.bg,
    required this.bgSurface,
    required this.bgRaised,
    required this.bgPanel,
    required this.bgModal,
    required this.bgPopup,
    required this.bgSunken,
    required this.borderSubtle,
    required this.borderMuted,
    required this.borderWeak,
    required this.borderControl,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDisabled,
    required this.primary,
    required this.primaryText,
    required this.primaryBg,
    required this.onPrimary,
    required this.brandEnd,
    required this.brandAccent,
    required this.onBrandAccent,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.dangerFill,
    required this.onDanger,
    required this.info,
    required this.infoBg,
    required this.purple,
    required this.orange,
    required this.teal,
    required this.snackBg,
    required this.onSnack,
    required this.scrim,
    required this.shadow,
  });

  final Brightness brightness;

  // ── Superficies (de atrás hacia adelante) ──────────────────────────────────
  /// Lienzo de cada pantalla.
  final Color bg;

  /// Tarjetas y filas de lista.
  final Color bgSurface;

  /// Elementos sobre una tarjeta (stepper, teclas del PIN, chips neutros).
  final Color bgRaised;

  /// Paneles laterales (carrito en tablet, drawer).
  final Color bgPanel;

  /// Diálogos y bottom sheets.
  final Color bgModal;

  /// Menús emergentes.
  final Color bgPopup;

  /// Relleno de campos de texto.
  final Color bgSunken;

  // ── Bordes ─────────────────────────────────────────────────────────────────
  final Color borderSubtle;
  final Color borderMuted;

  /// Borde fuerte decorativo: asas de arrastre, divisores marcados.
  final Color borderWeak;

  /// Contorno de lo que se toca o se llena (campos, botón outlined, puntos
  /// del PIN vacíos): ≥ 3:1 contra bg, bgSurface y bgRaised (WCAG 1.4.11).
  final Color borderControl;

  // ── Texto ──────────────────────────────────────────────────────────────────
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDisabled;

  // ── Marca ──────────────────────────────────────────────────────────────────
  /// Relleno de marca pastel (botones, selección). Texto encima: [onPrimary].
  final Color primary;

  /// Marca como texto sobre superficies (AA en ambos temas).
  final Color primaryText;

  /// Tinte de marca para fondos de selección.
  final Color primaryBg;
  final Color onPrimary;

  /// Pareja del degradado de marca (lila). Usar con moderación.
  final Color brandEnd;

  /// Acento menta: sólo para el CTA de cobro y la celebración de venta.
  /// Es el único elemento menta de la pantalla, para que "Cobrar" salte a la vista.
  final Color brandAccent;

  /// Texto/ícono sobre [brandAccent].
  final Color onBrandAccent;

  // ── Semánticos ─────────────────────────────────────────────────────────────
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;

  /// Relleno de botones destructivos (texto [onDanger] encima).
  final Color dangerFill;

  /// Texto/ícono sobre [dangerFill].
  final Color onDanger;
  final Color info;
  final Color infoBg;

  // ── Acentos (categorías, accesos rápidos, gráficos) ─────────────────────────
  final Color purple;
  final Color orange;
  final Color teal;

  // ── Overlays ───────────────────────────────────────────────────────────────
  /// Fondo de snackbars: siempre oscuro, para que los tonos de
  /// [OmniPalette.dark] se lean igual en ambos temas.
  final Color snackBg;
  final Color onSnack;
  final Color scrim;
  final Color shadow;

  /// Fondo de vistas de cámara/medios.
  Color get mediaBg => _black;

  bool get isDark => brightness == Brightness.dark;

  /// Degradado de marca: KPI héroe, splash y CTAs de marca.
  LinearGradient get brandGradient => LinearGradient(
    colors: [primary, brandEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Sombra suave para tarjetas en tema claro; en oscuro la jerarquía la dan
  /// las superficies y los bordes.
  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [BoxShadow(color: shadow, blurRadius: 12, offset: const Offset(0, 2))];

  /// Sombra para elementos flotantes (CTA, hero, sheets).
  List<BoxShadow> get floatingShadow => [
    BoxShadow(
      color: isDark ? _black.withAlpha(110) : shadow.withAlpha(40),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  /// Halo de color bajo un CTA de marca.
  List<BoxShadow> glow(Color color) => [
    BoxShadow(
      color: color.withAlpha(isDark ? 70 : 60),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];

  /// Confeti de la celebración de venta: pastel de la marca + cielo y
  /// mantequilla. Decorativo (no transmite información), igual en ambos temas.
  List<Color> get confetti => const [
    Color(0xFFC9C2F7), // lavanda
    Color(0xFFE3CCF5), // lila
    Color(0xFFB4EBD3), // menta
    Color(0xFFBFE0F7), // cielo
    Color(0xFFFBE7A1), // mantequilla
  ];

  static const Color transparent = Color(0x00000000);
  static const Color _black = Color(0xFF000000);
  static const Color _white = Color(0xFFFFFFFF);

  // ── Instancias ─────────────────────────────────────────────────────────────

  /// Grafito con matiz lavanda, en capas (no negro puro).
  static const OmniPalette dark = OmniPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0F0E17),
    bgSurface: Color(0xFF171622),
    bgRaised: Color(0xFF1F1D2D),
    bgPanel: Color(0xFF13121C),
    bgModal: Color(0xFF1A1927),
    bgPopup: Color(0xFF24223A),
    bgSunken: Color(0xFF13121C),
    borderSubtle: Color(0xFF24223A),
    borderMuted: Color(0xFF2A283F),
    borderWeak: Color(0xFF3B3854),
    borderControl: Color(0xFF6E6A8C),
    textPrimary: Color(0xFFEFEEF6),
    textSecondary: Color(0xFFABA8C0),
    textMuted: Color(0xFF8A879F),
    textDisabled: Color(0xFF575470),
    primary: Color(0xFFC9C2F7),
    primaryText: Color(0xFFC9C2F7),
    primaryBg: Color(0x29C9C2F7), // 16 %
    onPrimary: Color(0xFF241C5E),
    brandEnd: Color(0xFFE3CCF5),
    brandAccent: Color(0xFFB4EBD3),
    onBrandAccent: Color(0xFF0D4A35),
    success: Color(0xFF34D399),
    successBg: Color(0x2434D399), // 14 %
    warning: Color(0xFFFBBF24),
    warningBg: Color(0x24FBBF24),
    danger: Color(0xFFF87171),
    dangerBg: Color(0x24F87171),
    dangerFill: Color(0xFFDC2626),
    onDanger: _white,
    info: Color(0xFF60A5FA),
    infoBg: Color(0x2460A5FA),
    purple: Color(0xFFA78BFA),
    orange: Color(0xFFFBC77A), // ámbar suave (no rojizo)
    teal: Color(0xFF2DD4BF),
    snackBg: Color(0xFF24223A),
    onSnack: Color(0xFFEFEEF6),
    scrim: Color(0x99000000),
    shadow: Color(0x66000000),
  );

  /// Blanco con matiz lavanda, tarjetas blancas y bordes suaves.
  static const OmniPalette light = OmniPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF6F5FC),
    bgSurface: Color(0xFFFFFFFF),
    bgRaised: Color(0xFFF0EEF8),
    bgPanel: Color(0xFFFFFFFF),
    bgModal: Color(0xFFFFFFFF),
    bgPopup: Color(0xFFFFFFFF),
    bgSunken: Color(0xFFF0EEF8),
    borderSubtle: Color(0xFFE9E7F3),
    borderMuted: Color(0xFFDFDCEC),
    borderWeak: Color(0xFFC9C5DB),
    borderControl: Color(0xFF86829F),
    textPrimary: Color(0xFF1D1B2E),
    textSecondary: Color(0xFF4A475E),
    textMuted: Color(0xFF5E5B73),
    textDisabled: Color(0xFFA3A0B5),
    primary: Color(0xFFC9C2F7),
    primaryText: Color(0xFF5246C2),
    primaryBg: Color(0x40C9C2F7), // 25 %
    onPrimary: Color(0xFF2E2470),
    brandEnd: Color(0xFFE3CCF5),
    brandAccent: Color(0xFFB4EBD3),
    onBrandAccent: Color(0xFF0D4A35),
    success: Color(0xFF047857),
    successBg: Color(0x1F10B981), // 12 %
    warning: Color(0xFFA14A06),
    warningBg: Color(0x24F59E0B), // 14 %
    danger: Color(0xFFB91C1C),
    dangerBg: Color(0x1AEF4444), // 10 %
    dangerFill: Color(0xFFDC2626),
    onDanger: _white,
    info: Color(0xFF1D4ED8),
    infoBg: Color(0x1A3B82F6),
    purple: Color(0xFF7C3AED),
    orange: Color(0xFF8F5A00), // ámbar profundo, AA sobre su tinte
    teal: Color(0xFF0F766E),
    snackBg: Color(0xFF1D1B2E),
    onSnack: Color(0xFFF6F5FC),
    scrim: Color(0x661D1B2E),
    shadow: Color(0x141D1B2E),
  );

  @override
  OmniPalette copyWith({Brightness? brightness}) =>
      (brightness ?? this.brightness) == Brightness.dark ? dark : light;

  @override
  OmniPalette lerp(OmniPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return OmniPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: l(bg, other.bg),
      bgSurface: l(bgSurface, other.bgSurface),
      bgRaised: l(bgRaised, other.bgRaised),
      bgPanel: l(bgPanel, other.bgPanel),
      bgModal: l(bgModal, other.bgModal),
      bgPopup: l(bgPopup, other.bgPopup),
      bgSunken: l(bgSunken, other.bgSunken),
      borderSubtle: l(borderSubtle, other.borderSubtle),
      borderMuted: l(borderMuted, other.borderMuted),
      borderWeak: l(borderWeak, other.borderWeak),
      borderControl: l(borderControl, other.borderControl),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      textDisabled: l(textDisabled, other.textDisabled),
      primary: l(primary, other.primary),
      primaryText: l(primaryText, other.primaryText),
      primaryBg: l(primaryBg, other.primaryBg),
      onPrimary: l(onPrimary, other.onPrimary),
      brandEnd: l(brandEnd, other.brandEnd),
      brandAccent: l(brandAccent, other.brandAccent),
      onBrandAccent: l(onBrandAccent, other.onBrandAccent),
      success: l(success, other.success),
      successBg: l(successBg, other.successBg),
      warning: l(warning, other.warning),
      warningBg: l(warningBg, other.warningBg),
      danger: l(danger, other.danger),
      dangerBg: l(dangerBg, other.dangerBg),
      dangerFill: l(dangerFill, other.dangerFill),
      onDanger: l(onDanger, other.onDanger),
      info: l(info, other.info),
      infoBg: l(infoBg, other.infoBg),
      purple: l(purple, other.purple),
      orange: l(orange, other.orange),
      teal: l(teal, other.teal),
      snackBg: l(snackBg, other.snackBg),
      onSnack: l(onSnack, other.onSnack),
      scrim: l(scrim, other.scrim),
      shadow: l(shadow, other.shadow),
    );
  }
}

/// Tono semántico de un componente (badge, snackbar, avatar, banner).
enum OmniTone { neutral, brand, success, warning, danger, info }

extension OmniToneColors on OmniPalette {
  /// Color de primer plano (texto/ícono) del tono, AA sobre [toneBg].
  Color toneFg(OmniTone tone) => switch (tone) {
    OmniTone.neutral => textSecondary,
    OmniTone.brand => primaryText,
    OmniTone.success => success,
    OmniTone.warning => warning,
    OmniTone.danger => danger,
    OmniTone.info => info,
  };

  /// Tinte de fondo del tono.
  Color toneBg(OmniTone tone) => switch (tone) {
    OmniTone.neutral => bgRaised,
    OmniTone.brand => primaryBg,
    OmniTone.success => successBg,
    OmniTone.warning => warningBg,
    OmniTone.danger => dangerBg,
    OmniTone.info => infoBg,
  };
}
