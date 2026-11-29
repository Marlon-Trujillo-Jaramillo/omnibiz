import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

Future<void> _pump(WidgetTester tester, {required bool reduceMotion}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reduceMotion);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: OmniTheme.light(),
      home: const Scaffold(body: OmniSkeletonList(count: 2)),
    ),
  );
}

void main() {
  testWidgets('con reducir movimiento el brillo no corre en bucle', (
    tester,
  ) async {
    await _pump(tester, reduceMotion: true);
    // pumpAndSettle falla si queda una animación en bucle.
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('sin reducir movimiento el brillo sigue animándose', (
    tester,
  ) async {
    await _pump(tester, reduceMotion: false);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });
}
