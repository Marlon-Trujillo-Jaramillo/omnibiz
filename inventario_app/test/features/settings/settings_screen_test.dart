import 'package:inventario_app/shared/providers/database_provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/settings/presentation/screens/settings_screen.dart';
import 'package:inventario_app/features/stores/domain/entities/store_entity.dart';
import 'package:inventario_app/features/stores/presentation/providers/stores_notifier.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

class _FakeStores extends StoresNotifier {
  @override
  Future<List<StoreEntity>> build() async => const [];
}

class _FakeStore extends CurrentStoreNotifier {
  @override
  int? build() => 1;
}

Future<void> _pump(WidgetTester tester, {Map<String, String>? storage}) async {
  FlutterSecureStorage.setMockInitialValues(storage ?? {});
  // Alto suficiente para que toda la pantalla de Ajustes quede construida.
  tester.view.physicalSize = const Size(390, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(
          await tester.runAsync(
                () => databaseFactoryMemory.openDatabase(
                  'ajustes_${DateTime.now().microsecondsSinceEpoch}.db',
                ),
              )
              as Database,
        ),
        storesProvider.overrideWith(_FakeStores.new),
        currentStoreProvider.overrideWith(_FakeStore.new),
      ],
      child: MaterialApp(
        theme: OmniTheme.light(),
        home: const SettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la llave Bre-B sin configurar lleva el estado como etiqueta', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Llave Bre-B'), findsOneWidget);
    final tag = find.widgetWithText(OmniTag, 'Sin configurar');
    expect(tag, findsOneWidget);
    expect(tester.widget<OmniTag>(tag).tone, OmniTone.neutral);
  });

  testWidgets('con llave configurada el título sigue siendo Llave Bre-B', (
    tester,
  ) async {
    await _pump(tester, storage: {'breb_key': '3001234567'});
    expect(find.text('Llave Bre-B'), findsOneWidget);
    expect(find.text('Sin configurar'), findsNothing);
  });

  testWidgets('las filas de moneda no repiten el código como subtítulo', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Peso Colombiano (COP)'), findsOneWidget);
    expect(find.text('COP'), findsNothing);
    expect(find.text('USD'), findsNothing);
  });

  testWidgets('los títulos de fila comparten el mismo estilo', (tester) async {
    await _pump(tester);
    TextStyle? styleOf(String text) =>
        tester.widget<Text>(find.text(text)).style;
    final expected = tester.element(find.byType(SettingsScreen)).text.rowTitle;
    for (final t in [
      'Tema',
      'Llave Bre-B',
      'QR de tu banco',
      'Abrir el recibo al vender',
      'Peso Colombiano (COP)',
      'Dólar Estadounidense (USD)',
    ]) {
      final s = styleOf(t)!;
      expect(s.fontSize, expected.fontSize, reason: t);
      expect(s.fontWeight, expected.fontWeight, reason: t);
    }
  });

  testWidgets('la facturación electrónica viene apagada y pide activarla', (
    tester,
  ) async {
    await _pump(tester);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('FACTURACIÓN ELECTRÓNICA (DIAN)'), findsOneWidget);
    expect(find.text('Desactivada'), findsOneWidget);
    expect(find.text('Activar'), findsOneWidget);
  });
}
