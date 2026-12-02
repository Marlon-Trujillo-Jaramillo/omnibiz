import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/database/store_migration.dart';
import 'package:inventario_app/core/demo/demo_seed.dart';
import 'package:inventario_app/features/assistant/presentation/providers/store_assistant_notifier.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';
import 'package:sembast/sembast_memory.dart';

class _TiendaDemo extends CurrentStoreNotifier {
  @override
  int? build() => 1;
}

/// Con la tienda de ejemplo del demo (43 productos, 250 ventas, fiado) en una
/// base en memoria: el asistente responde con datos reales del celular.
void main() {
  late ProviderContainer c;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    final db = await databaseFactoryMemory.openDatabase(
      'asistente_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    addTearDown(db.close);
    await ensureStoresMigrated(db);
    await DemoSeed.reset(db);
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        currentStoreProvider.overrideWith(_TiendaDemo.new),
      ],
    );
    addTearDown(c.dispose);
  });

  Future<String> preguntar(String texto) async {
    final sub = c.listen(storeAssistantProvider, (_, __) {});
    addTearDown(sub.close);
    await c.read(storeAssistantProvider.notifier).preguntar(texto);
    return c.read(storeAssistantProvider).mensajes.last.texto;
  }

  test('responde fiado, stock bajo, ventas de hoy y pedido', () async {
    expect(await preguntar('¿Quién me debe?'), contains('te deben'));
    expect(await preguntar('¿Qué se me está acabando?'), contains('acabando'));
    expect(await preguntar('¿Cuánto vendí hoy?'), startsWith('Hoy llevas'));
    expect(
      await preguntar('¿Qué le pido al proveedor?'),
      contains('Costo estimado'),
    );
  });

  test('guarda la conversación en orden y no queda pensando', () async {
    await preguntar('ayuda');
    final estado = c.read(storeAssistantProvider);
    expect(estado.mensajes, hasLength(2));
    expect(estado.mensajes.first.delTendero, isTrue);
    expect(estado.mensajes.last.delTendero, isFalse);
    expect(estado.pensando, isFalse);
  });
}
