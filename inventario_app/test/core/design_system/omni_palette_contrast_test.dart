import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

/// Contraste WCAG entre dos colores opacos.
double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, p) in [
    ('claro', OmniPalette.light),
    ('oscuro', OmniPalette.dark),
  ]) {
    group('paleta $name', () {
      final backgrounds = [p.bg, p.bgSurface, p.bgRaised];

      test('borderControl ≥ 3:1 sobre los fondos (WCAG 1.4.11)', () {
        for (final bg in backgrounds) {
          expect(_ratio(p.borderControl, bg), greaterThanOrEqualTo(3));
        }
      });

      test('textMuted ≥ 4.5:1 sobre los fondos (WCAG 1.4.3)', () {
        for (final bg in backgrounds) {
          expect(_ratio(p.textMuted, bg), greaterThanOrEqualTo(4.5));
        }
      });

      test('primaryText (trazos finos) ≥ 3:1 sobre bgSurface', () {
        expect(_ratio(p.primaryText, p.bgSurface), greaterThanOrEqualTo(3));
      });

      test('texto sobre la marca y el CTA de cobro ≥ 4.5:1', () {
        expect(_ratio(p.onPrimary, p.primary), greaterThanOrEqualTo(4.5));
        expect(
          _ratio(p.onBrandAccent, p.brandAccent),
          greaterThanOrEqualTo(4.5),
        );
      });
    });
  }
}
