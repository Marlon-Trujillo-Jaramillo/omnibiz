import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/onboarding/presentation/widgets/cart_turntable.dart';

void main() {
  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduceMotion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: const Scaffold(body: Center(child: CartTurntable(size: 200))),
      ),
    );
  }

  CartTurntableState state(WidgetTester tester) =>
      tester.state<CartTurntableState>(find.byType(CartTurntable));

  test('los 48 cuadros están declarados como assets', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (var i = 0; i < CartTurntable.frameCount; i++) {
      final data = await rootBundle.load(CartTurntable.frameAsset(i));
      expect(data.lengthInBytes, greaterThan(0));
    }
  });

  testWidgets('gira solo', (tester) async {
    await pump(tester);
    final start = state(tester).frame;
    await tester.pump(const Duration(seconds: 2));
    expect(state(tester).frame, isNot(start));
  });

  testWidgets('se puede girar arrastrando', (tester) async {
    await pump(tester, reduceMotion: true);
    final start = state(tester).frame;
    await tester.drag(find.byType(CartTurntable), const Offset(-120, 0));
    await tester.pump();
    expect(state(tester).frame, isNot(start));
  });

  testWidgets('con reducir movimiento no gira solo', (tester) async {
    await pump(tester, reduceMotion: true);
    final start = state(tester).frame;
    await tester.pump(const Duration(seconds: 3));
    expect(state(tester).frame, start);
  });

  testWidgets('se anuncia como imagen con instrucción de giro', (tester) async {
    await pump(tester);
    expect(find.bySemanticsLabel('Carrito de compras en 3D'), findsOneWidget);
  });
}
